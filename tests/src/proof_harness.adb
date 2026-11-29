with Legder;
with Legder.Log;
with Legder.Record_Format;
with Legder.Store;

procedure Proof_Harness with SPARK_Mode is
   use type Legder.Sequence;
   use type Legder.Record_Format.Op_Kind;
   use type Legder.Key;
   use type Legder.Block_Index;

   Block_Count : constant Legder.Block_Index := 1;
   subtype Device_Index is Legder.Block_Index range 0 .. Block_Count;
   type Device_Blocks is array (Device_Index) of Legder.Block;

   Disk : Device_Blocks := [others => [others => 16#FF#]];

   procedure Read
     (Index : Legder.Block_Index;
      Data  : out Legder.Block)
   with Global => (Input => Disk)
   is
   begin
      if Index > Block_Count then
         Data := [others => 16#FF#];
      else
         Data := Disk (Index);
      end if;
   end Read;

   procedure Write
     (Index : Legder.Block_Index;
      Data  : Legder.Block)
   with Global => (In_Out => Disk)
   is
   begin
      if Index <= Block_Count then
         Disk (Index) := Data;
      end if;
   end Write;

   procedure Sync with Global => null is
   begin
      null;
   end Sync;

   package L is new Legder.Log
     (Block_Count, Read, Write, Sync);
   package KV is new Legder.Store
     (Block_Count, Read, Write, Sync);

   S        : L.State;
   Replayed : Natural;
   K        : constant Legder.Key :=
     (Length => 1, Bytes => [1 => 16#6B#, others => 0]);
   V        : constant Legder.Value :=
     (Length => 1, Bytes => [1 => 16#76#, others => 0]);
   Seen     : Legder.Record_Format.Log_Record;
   Visits   : Natural := 0;
   Success  : Boolean;
   Visited  : Natural;

   procedure Visit (R : Legder.Record_Format.Log_Record)
     with Global => (In_Out => Visits, Output => Seen),
          Post => Visits = Visits'Old + 1
                  and then Seen.Seq = R.Seq
                  and then Seen.Kind = R.Kind
                  and then Seen.K = R.K;

   procedure Visit (R : Legder.Record_Format.Log_Record) is
   begin
      Visits := Visits + 1;
      Seen := R;
   end Visit;

   procedure Replay is new L.Scan (Visit);

   Store_State : KV.Store;
   Store_Replayed : Natural;
   Found : Boolean;
   Got   : Legder.Value;
begin
   L.Open (S, Replayed);
   pragma Assert (Replayed = 0);

   L.Append
     (S,
      Legder.Record_Format.Put,
      K,
      V,
      Success);
   pragma Assert (Success);

   Replay (S, Visited);
   pragma Assert (Visited = 1);
   pragma Assert (Visits = 1);
   pragma Assert (Seen.Seq = 1);
   pragma Assert (Seen.Kind = Legder.Record_Format.Put);
   pragma Assert (Seen.K = K);

   Disk := [others => [others => 16#FF#]];
   KV.Open (Store_State, Store_Replayed);
   pragma Assert (Store_Replayed = 0);

   KV.Put (Store_State, K, V, Success);
   pragma Assert (Success);
   KV.Get (Store_State, K, Got, Found);
   pragma Assert (Found);
   pragma Assert (Legder.Same (Got, V));

   KV.Delete (Store_State, K, Success);
   pragma Assert (Success);
   KV.Get (Store_State, K, Got, Found);
   pragma Assert (not Found);

   KV.Open (Store_State, Store_Replayed);
   pragma Assert (Store_Replayed = 2);
   KV.Get (Store_State, K, Got, Found);
   pragma Assert (not Found);
end Proof_Harness;
