with Legder;
with Legder.Log;
with Legder.RAM_Device;
with Legder.Record_Format;

procedure Proof_Harness with SPARK_Mode is
   package Dev renames Legder.RAM_Device;
   package L is new Legder.Log
     (Dev.Block_Count, Dev.Read, Dev.Write, Dev.Sync);

   S        : L.State;
   Replayed : Natural;
   K        : Legder.Key;
   V        : Legder.Value;
   Seen     : Legder.Record_Format.Log_Record;
   Visits   : Natural := 0;
   Success  : Boolean;

   procedure Visit (R : Legder.Record_Format.Log_Record) is
   begin
      Visits := Visits + 1;
      Seen := R;
   end Visit;

   procedure Replay is new L.Scan (Visit);
begin
   Dev.Erase;
   L.Open (S, Replayed);
   pragma Assert (Replayed = 0);

   L.Append
     (S,
      Legder.Record_Format.Put,
      K,
      V,
      Success);
   pragma Assert (Success);

   Replay (S);
   pragma Assert (Visits = 1);
   pragma Assert (Seen.Seq = 1);
   pragma Assert (Seen.Kind = Legder.Record_Format.Put);
   pragma Assert (Seen.K = K);
   pragma Assert (Legder.Same (Seen.V, V));
end Proof_Harness;
