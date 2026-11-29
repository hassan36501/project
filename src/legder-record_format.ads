--  The on-disk record: one block, one committed operation.
--
--    offset  size  field
--         0     4  Magic     16#4C444752# (integer "LDGR", bytes "RGDL")
--         4     8  Sequence  little-endian
--        12     1  Kind      0 = Put, 1 = Delete
--        13     1  Key_Len   0 .. Max_Key
--        14     2  Val_Len   0 .. Max_Value, little-endian
--        16    32  Key       padded with zero
--        48   256  Value     padded with zero
--       304   204  Reserved  zero; Decode rejects nonzero bytes
--       508     4  CRC       CRC-32 of bytes 0 .. 507, little-endian
--
--  Fixed layout, one record per block. Encode never fails. Decode is
--  total: it returns Valid = False for anything that is not a record,
--  including all-zero and all-FF blocks (erased flash), and a record
--  whose CRC does not match (torn write).
--
--  PROOF TARGET
--    R1  Decode (Encode (R)) is Equivalent to R for every R.
--    R2  Decode never reads outside the block (index safety).
--    R3  A block that Decodes as Valid with CRC matching was produced
--        by Encode, up to CRC collision.  (R3 is documentation, not a
--        proof obligation: CRC is not a proof.)

package Legder.Record_Format with SPARK_Mode is
   Magic : constant := 16#4C444752#;

   function Get_U32 (B : Block; At_Off : Block_Offset) return CRC32
     with
       Pre  => At_Off <= Block_Size - 4,
       Post =>
         Get_U32'Result =
           CRC32 (B (At_Off))
           + CRC32 (B (At_Off + 1)) * 256
           + CRC32 (B (At_Off + 2)) * 65_536
           + CRC32 (B (At_Off + 3)) * 16_777_216;

   function Get_U64 (B : Block; At_Off : Block_Offset) return Sequence
     with
       Pre  => At_Off <= Block_Size - 8,
       Post =>
         Get_U64'Result =
           Sequence (B (At_Off))
           + Sequence (B (At_Off + 1)) * 256
           + Sequence (B (At_Off + 2)) * 65_536
           + Sequence (B (At_Off + 3)) * 16_777_216
           + Sequence (B (At_Off + 4)) * 4_294_967_296
           + Sequence (B (At_Off + 5)) * 1_099_511_627_776
           + Sequence (B (At_Off + 6)) * 281_474_976_710_656
           + Sequence (B (At_Off + 7)) * 72_057_594_037_927_936;

   type Op_Kind is (Put, Delete);

   type Log_Record is record
      Seq  : Sequence := 0;
      Kind : Op_Kind  := Put;
      K    : Key;
      V    : Value;   --  ignored when Kind = Delete
   end record;

   function Magic_Valid (B : Block) return Boolean is
     (B (0) = 16#52# and then B (1) = 16#47#
      and then B (2) = 16#44# and then B (3) = 16#4C#)
     with Global => null;

   function Header_Valid (B : Block) return Boolean is
     (B (12) <= 1
      and then Natural (B (13)) <= Max_Key
      and then Natural (B (14)) + 256 * Natural (B (15)) <= Max_Value
      and then
        (if B (12) = 1 then B (14) = 0 and then B (15) = 0 else True))
     with Global => null;

   function Reserved_Zero (B : Block) return Boolean is
     (for all I in 304 .. 507 => B (I) = 0)
     with Global => null;

   function Checksum_Valid (B : Block) return Boolean is
     (Get_U32 (B, 508) = CRC (B (0 .. 507)))
     with Global => null;

   function Is_Valid_Block (B : Block) return Boolean is
     (Magic_Valid (B)
      and then Header_Valid (B)
      and then Reserved_Zero (B)
      and then Checksum_Valid (B))
     with Global => null;

   function Sequence_Of (B : Block) return Sequence is
     (Get_U64 (B, 4))
     with Global => null;

   function Encodes (B : Block; R : Log_Record) return Boolean is
     (Sequence_Of (B) = R.Seq
      and then B (12) = (if R.Kind = Put then 0 else 1)
      and then B (13) = Byte (R.K.Length)
      and then Natural (B (14)) + 256 * Natural (B (15))
        = (if R.Kind = Put then R.V.Length else 0)
      and then
        (for all I in 1 .. R.K.Length => B (15 + I) = R.K.Bytes (I))
      and then
        (if R.Kind = Put then
           (for all I in 1 .. R.V.Length => B (47 + I) = R.V.Bytes (I))
         else True))
     with Global => null;

   function Equivalent (Left, Right : Log_Record) return Boolean is
     (Left.Seq = Right.Seq
      and then Left.Kind = Right.Kind
      and then Left.K = Right.K
      and then
        (if Left.Kind = Put
         then Same (Left.V, Right.V)
         else True));

   procedure Encode (R : Log_Record; B : out Block)
     with Global => null,
          Post => Magic_Valid (B)
                  and then Header_Valid (B)
                  and then Reserved_Zero (B)
                  and then Checksum_Valid (B)
                  and then Encodes (B, R);

   procedure Decode (B : Block; R : out Log_Record; Valid : out Boolean)
     with
       Global => null,
       Post =>
         Valid = Is_Valid_Block (B)
         and then
         (if Valid then
            R.K.Length = Natural (B (13))
            and then
            (for all I in 1 .. R.K.Length =>
               R.K.Bytes (I) = B (15 + I))
            and then
            R.V.Length =
              (if B (12) = 0 then
                 Natural (B (14)) + 256 * Natural (B (15))
               else
                 0)
            and then
            (if B (12) = 0 then
               (for all I in 1 .. R.V.Length =>
                  R.V.Bytes (I) = B (47 + I))
             else
               True)
            and then
            R.Seq = Sequence_Of (B)
            and then
            R.Kind = (if B (12) = 0 then Put else Delete));
   --  Valid = True only when Magic, lengths, CRC and reserved bytes
   --  all check out.
   --  When Valid = False, R is unspecified.

end Legder.Record_Format;
