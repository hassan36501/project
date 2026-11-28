with Legder;
with Legder.RAM_Device;
with Legder.Store;

procedure Proof_Harness with SPARK_Mode is
   package Dev renames Legder.RAM_Device;
   package KV is new Legder.Store
     (Dev.Block_Count, Dev.Read, Dev.Write, Dev.Sync);

   S        : KV.Store;
   Replayed : Natural;
   K        : Legder.Key;
   V        : Legder.Value;
   Result   : Legder.Value;
   Found    : Boolean;
   Success  : Boolean;
begin
   Dev.Erase;
   KV.Open (S, Replayed);
   pragma Assert (Replayed = 0);

   KV.Put (S, K, V, Success);
   pragma Assert (Success);
   KV.Get (S, K, Result, Found);
   pragma Assert (Found and then Legder.Same (Result, V));

   KV.Delete (S, K, Success);
   pragma Assert (Success);
   KV.Get (S, K, Result, Found);
   pragma Assert (not Found);
end Proof_Harness;
