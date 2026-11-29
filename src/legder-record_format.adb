package body Legder.Record_Format with SPARK_Mode is

   Off_Magic  : constant := 0;
   Off_Seq    : constant := 4;
   Off_Kind   : constant := 12;
   Off_KLen   : constant := 13;
   Off_VLen   : constant := 14;
   Off_Key    : constant := 16;
   Off_Value  : constant := 48;
   Off_CRC    : constant := 508;

   function Get_U32 (B : Block; At_Off : Block_Offset) return CRC32 is
      X : CRC32 := 0;
   begin
      for I in reverse 0 .. 3 loop
         X := X * 256 + CRC32 (B (At_Off + I));
      end loop;

      return X;
   end Get_U32;

   function Get_U64 (B : Block; At_Off : Block_Offset) return Sequence is
      X : Sequence := 0;
   begin
      for I in reverse 0 .. 7 loop
         X := X * 256 + Sequence (B (At_Off + I));
      end loop;

      return X;
   end Get_U64;

   procedure Encode (R : Log_Record; B : out Block) is
   begin
      B := [others => 0];

      B (0) := 16#52#;
      B (1) := 16#47#;
      B (2) := 16#44#;
      B (3) := 16#4C#;
      pragma Assert (B (0) = 16#52# and then B (1) = 16#47#);
      pragma Assert (B (2) = 16#44# and then B (3) = 16#4C#);
      pragma Assert (Get_U32 (B, Off_Magic) = Magic);

      declare
         X : Sequence := R.Seq;
      begin
         for I in 0 .. 7 loop
            B (Off_Seq + I) := Byte (X and 16#FF#);
            X := X / 256;
         end loop;
      end;
      pragma Assert (Get_U64 (B, Off_Seq) = R.Seq);
      pragma Assert (Sequence_Of (B) = R.Seq);

      B (Off_Kind) := (case R.Kind is
                         when Put    => 0,
                         when Delete => 1);
      pragma Assert
        (B (Off_Kind) = (if R.Kind = Put then 0 else 1));

      B (Off_KLen) := Byte (R.K.Length);
      pragma Assert (Natural (B (Off_KLen)) = R.K.Length);
      pragma Assert (B (Off_KLen) = Byte (R.K.Length));

      B (Off_VLen) := Byte
        ((if R.Kind = Put then R.V.Length else 0) mod 256);
      B (Off_VLen + 1) := Byte
        ((if R.Kind = Put then R.V.Length else 0) / 256);

      pragma Assert
        (Natural (B (Off_VLen))
         + 256 * Natural (B (Off_VLen + 1))
         = (if R.Kind = Put then R.V.Length else 0));

      for I in 1 .. R.K.Length loop
         pragma Loop_Invariant
           (B (Off_Kind) = (if R.Kind = Put then 0 else 1));
         pragma Loop_Invariant (B (Off_KLen) = Byte (R.K.Length));
         pragma Loop_Invariant
           (Natural (B (Off_VLen))
            + 256 * Natural (B (Off_VLen + 1))
            = (if R.Kind = Put then R.V.Length else 0));
         pragma Loop_Invariant (Magic_Valid (B));
         pragma Loop_Invariant (Header_Valid (B));
         pragma Loop_Invariant (Reserved_Zero (B));
         pragma Loop_Invariant (Sequence_Of (B) = R.Seq);
         pragma Loop_Invariant
           (for all J in 1 .. I - 1 =>
              B (Off_Key + J - 1) = R.K.Bytes (J));
         B (Off_Key + I - 1) := R.K.Bytes (I);
      end loop;

      if R.Kind = Put then
         for I in 1 .. R.V.Length loop
            pragma Loop_Invariant
              (B (Off_Kind) = (if R.Kind = Put then 0 else 1));
            pragma Loop_Invariant (B (Off_KLen) = Byte (R.K.Length));
            pragma Loop_Invariant
              (Natural (B (Off_VLen))
               + 256 * Natural (B (Off_VLen + 1)) = R.V.Length);
            pragma Loop_Invariant (Magic_Valid (B));
            pragma Loop_Invariant (Header_Valid (B));
            pragma Loop_Invariant (Reserved_Zero (B));
            pragma Loop_Invariant (Sequence_Of (B) = R.Seq);
            pragma Loop_Invariant
              (for all J in 1 .. R.K.Length =>
                 B (Off_Key + J - 1) = R.K.Bytes (J));
            pragma Loop_Invariant
              (for all J in 1 .. I - 1 =>
                 B (Off_Value + J - 1) = R.V.Bytes (J));
            B (Off_Value + I - 1) := R.V.Bytes (I);
         end loop;
      end if;

      declare
         X : constant CRC32 := CRC (B (0 .. Off_CRC - 1));
      begin
         B (Off_CRC)     := Byte (X mod 256);
         B (Off_CRC + 1) := Byte ((X / 256) mod 256);
         B (Off_CRC + 2) := Byte ((X / 65_536) mod 256);
         B (Off_CRC + 3) := Byte ((X / 16_777_216) mod 256);
      end;
      pragma Assert (Magic_Valid (B));
      pragma Assert (Header_Valid (B));
      pragma Assert (Reserved_Zero (B));
      pragma Assert (Checksum_Valid (B));
      pragma Assert (Sequence_Of (B) = R.Seq);
      pragma Assert (Encodes (B, R));
      pragma Assert (Is_Valid_Block (B));
   end Encode;

   procedure Decode (B : Block; R : out Log_Record; Valid : out Boolean) is
      KL : constant Natural := Natural (B (Off_KLen));
      VL : constant Natural :=
        Natural (B (Off_VLen))
        + 256 * Natural (B (Off_VLen + 1));
   begin
      R := (others => <>);
      Valid := False;

      if B (Off_Kind) > 1
        or else KL > Max_Key
        or else VL > Max_Value
        or else (B (Off_Kind) = 1 and then VL /= 0)
      then
         return;
      end if;

      if not Is_Valid_Block (B) then
         return;
      end if;

      R.Seq := Get_U64 (B, Off_Seq);
      R.Kind := (if B (Off_Kind) = 0 then Put else Delete);

      R.K.Length := KL;

      for I in 1 .. KL loop
         pragma Loop_Invariant
           (for all J in 1 .. I - 1 =>
              R.K.Bytes (J) = B (Off_Key + J - 1));

         R.K.Bytes (I) := B (Off_Key + I - 1);
      end loop;

      pragma Assert
        (for all I in 1 .. KL =>
           R.K.Bytes (I) = B (Off_Key + I - 1));

      if R.Kind = Put then
         R.V.Length := VL;

         for I in 1 .. VL loop
            pragma Loop_Invariant
              (for all J in 1 .. I - 1 =>
                 R.V.Bytes (J) = B (Off_Value + J - 1));

            R.V.Bytes (I) := B (Off_Value + I - 1);
         end loop;

         pragma Assert
           (for all I in 1 .. VL =>
              R.V.Bytes (I) = B (Off_Value + I - 1));
      end if;

      pragma Assert (R.Seq = Get_U64 (B, Off_Seq));

      pragma Assert
        (R.Kind = (if B (Off_Kind) = 0 then Put else Delete));

      pragma Assert (R.K.Length = KL);

      pragma Assert (R.V.Length = (if R.Kind = Put then VL else 0));

      Valid := True;
   end Decode;

end Legder.Record_Format;
