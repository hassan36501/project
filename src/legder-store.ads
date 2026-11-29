--  The store: a bounded key-value map, durable through Legder.Log.
--
--  The in-memory table maintains live entries in sorted key order.
--  Get uses binary search, while Put and Delete maintain the
--  sorted array.
--
--  Put and Delete commit to the log before updating the table.
--  Open replays the log to rebuild the in-memory table.
--
--  PROOF TARGETS
--    S1: After Open, Get returns the latest committed value for
--        each key, or reports it absent after Delete.
--    S2: The table changes only after a successful log append.
--    S3: The table never overflows. A new key cannot be inserted
--        into a full table.
--
--  The formal SPARK ghost model and proofs must establish S1,
--  S2 and S3 for Open, Put and Delete.

with Legder.Log;

generic
   Block_Count : Block_Index;
   with procedure Read  (Index : Block_Index; Data : out Block);
   with procedure Write (Index : Block_Index; Data : Block);
   with procedure Sync;
package Legder.Store with SPARK_Mode is
   pragma Unevaluated_Use_Of_Old (Allow);

   Max_Entries : constant := 256;

   --  Live keys the table can hold. Bounded; a full table refuses new
   --  keys rather than allocating.
   type Store is limited private;

   --  Ghost view of the store's logical contents.
   type Model_Entry is record
      Present : Boolean := False;
      K       : Key;
      V       : Value;
   end record;

   type Model_Array is array (1 .. Max_Entries) of Model_Entry;

   function Count (S : Store) return Natural;
   --  Live keys.

   function Is_Open (S : Store) return Boolean
     with Ghost;

   function Has_Key (S : Store; K : Key) return Boolean
     with Ghost;

   function Has_Value (S : Store; K : Key; V : Value) return Boolean
     with Ghost;

   function Model_Of (S : Store) return Model_Array
     with Ghost;

   function Key_Before (Left, Right : Key) return Boolean
     with Ghost;

   function Model_Ordered (M : Model_Array; Live : Natural) return Boolean
     with Ghost,
       Pre => Live <= M'Length;

   function Model_Count (M : Model_Array) return Natural
     with Ghost;

   function Model_Equal
     (Left, Right : Model_Array) return Boolean
     with Ghost;

   --  True when both models contain the same mappings, except possibly
   --  for the specified key.
   function Model_Equal_Except
     (Left, Right : Model_Array;
      Left_Live, Right_Live : Natural;
      Except_Key  : Key) return Boolean
     with
       Ghost,
       Pre => Left_Live <= Left'Length
              and then Right_Live <= Right'Length
              and then Model_Ordered (Left, Left_Live)
              and then Model_Ordered (Right, Right_Live);

   function Model_Contains
     (M : Model_Array;
      K : Key) return Boolean
     with Ghost;

   function Model_Value
     (M : Model_Array;
      K : Key) return Value
     with
       Ghost,
       Pre => Model_Contains (M, K);

   procedure Open (S : out Store; Replayed : out Natural)
     with Post => Is_Open (S)
                 and then Count (S) <= Replayed
                 and then Model_Ordered (Model_Of (S), Count (S));
   --  Recovers from the device. Replayed is the number of committed
   --  records found and applied.

   procedure Put
     (S       : in out Store;
      K       : Key;
      V       : Value;
      Success : out Boolean)
   with
     Pre => Is_Open (S),
     Post =>
       (if not Success then
           Is_Open (S)
           and then Model_Equal (Model_Of (S), Model_Of (S)'Old)
        else
           Is_Open (S)
           and then Has_Key (S, K)
           and then Has_Value (S, K, V)
           and then
             Model_Equal_Except
               (Model_Of (S)'Old, Model_Of (S),
                Count (S)'Old, Count (S), K));
   --  Durable on return with Success. False when the log is full or
   --  the table is full and K is new. A failed Put preserves the model.

   procedure Delete
     (S       : in out Store;
      K       : Key;
      Success : out Boolean)
   with
     Pre => Is_Open (S),
     Post =>
       (if not Success then
           Is_Open (S)
           and then Model_Equal (Model_Of (S), Model_Of (S)'Old)
        else
           Is_Open (S)
           and then not Has_Key (S, K)
           and then
             Model_Equal_Except
               (Model_Of (S)'Old, Model_Of (S),
                Count (S)'Old, Count (S), K));
   --  Durable on return with Success. Deleting an absent key is a
   --  successful no-op that still writes a record. A failed Delete
   --  preserves the model.

   procedure Get
     (S     : Store;
      K     : Key;
      V     : out Value;
      Found : out Boolean)
   with
     Pre => Is_Open (S),
     Post =>
       (if Found then
           Has_Key (S, K)
           and then Has_Value (S, K, V)
        else
           not Has_Key (S, K));

private

   type Entry_Rec is record
      Live : Boolean := False;
      K    : Key;
      V    : Value;
   end record;

   type Entry_Index is range 1 .. Max_Entries;
   type Entry_Array is array (Entry_Index) of Entry_Rec;

   package L is new Legder.Log (Block_Count, Read, Write, Sync);

   subtype Live_Count is Natural range 0 .. Max_Entries;

   type Store is limited record
      Log   : L.State;
      Table : Entry_Array;
      Live  : Live_Count := 0;
   end record;

end Legder.Store;
