with Legder.Record_Format;

procedure Record_Proof_Harness with SPARK_Mode is
   use Legder.Record_Format;

   procedure Check_Round_Trip (Input : Log_Record)
     with Global => null;

   procedure Check_Round_Trip (Input : Log_Record) is
      Encoded : Legder.Block;
      Decoded : Log_Record;
      Valid   : Boolean;
   begin
      Encode (Input, Encoded);
      Decode (Encoded, Decoded, Valid);
      pragma Assert (Valid);
      pragma Assert (Equivalent (Decoded, Input));
   end Check_Round_Trip;

   Put_Record : constant Log_Record :=
     (Seq  => 42,
      Kind => Put,
      K    => (Length => 3,
               Bytes => [1 => 16#61#, 2 => 16#64#, 3 => 16#61#,
                         others => 0]),
      V    => (Length => 4,
               Bytes => [1 => 16#64#, 2 => 16#61#, 3 => 16#74#,
                         4 => 16#61#, others => 0]));
   Delete_Record : constant Log_Record :=
     (Seq  => 43,
      Kind => Delete,
      K    => (Length => 3,
               Bytes => [1 => 16#61#, 2 => 16#64#, 3 => 16#61#,
                         others => 0]),
      V    => (others => <>));
begin
   Check_Round_Trip (Put_Record);
   Check_Round_Trip (Delete_Record);
end Record_Proof_Harness;
