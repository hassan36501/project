with Legder.Record_Format;

package body Legder.Store with SPARK_Mode is

   function Key_Less (Left, Right : Key) return Boolean;

   function Table_Model
     (T : Entry_Array; Live : Natural) return Model_Array is
     ([for I in 1 .. Max_Entries =>
         (if I <= Live and then T (Entry_Index (I)).Live then
            (Present => True,
             K       => T (Entry_Index (I)).K,
             V       => T (Entry_Index (I)).V)
          else
            (Present => False, others => <>))]);

   function Model_Of (S : Store) return Model_Array is
     (Table_Model (S.Table, S.Live));

   function Key_Before (Left, Right : Key) return Boolean is
     (Key_Less (Left, Right));

   function Model_Ordered (M : Model_Array; Live : Natural) return Boolean is
     ((for all I in M'First .. Live => M (I).Present)
      and then
        (if Live > M'First then
           (for all I in M'First .. Live - 1 =>
              Key_Before (M (I).K, M (I + 1).K))));

   function Model_Count (M : Model_Array) return Natural is
      Result : Natural := 0;
   begin
      for I in M'Range loop
         pragma Loop_Invariant
           (Result <= Natural (I - M'First));
         if M (I).Present then
            Result := Result + 1;
         end if;
      end loop;

      return Result;
   end Model_Count;

   function Model_Equal
     (Left, Right : Model_Array) return Boolean is
     (for all I in Left'Range =>
        Left (I).Present = Right (I).Present
        and then
          (if Left (I).Present then
             Left (I).K = Right (I).K
             and then Same (Left (I).V, Right (I).V)));

   --  Compare mappings while ignoring one key.
   function Model_Equal_Except
     (Left, Right : Model_Array;
      Left_Live, Right_Live : Natural;
      Except_Key  : Key) return Boolean
   is
      Left_Index  : Natural := Left'First;
      Right_Index : Natural := Right'First;
   begin
      for Step in 0 .. Left_Live + Right_Live loop
         pragma Loop_Invariant
           (Left_Index in Left'First .. Left_Live + 1);
         pragma Loop_Invariant
           (Right_Index in Right'First .. Right_Live + 1);

         while Left_Index <= Left_Live
           and then Left (Left_Index).K = Except_Key
         loop
            pragma Loop_Variant
              (Decreases => Left_Live + 1 - Left_Index);
            Left_Index := Left_Index + 1;
         end loop;

         while Right_Index <= Right_Live
           and then Right (Right_Index).K = Except_Key
         loop
            pragma Loop_Variant
              (Decreases => Right_Live + 1 - Right_Index);
            Right_Index := Right_Index + 1;
         end loop;

         if Left_Index > Left_Live then
            return Right_Index > Right_Live;
         end if;

         if Right_Index > Right_Live then
            return False;
         end if;

         if Left (Left_Index).K /= Right (Right_Index).K
           or else not Same
             (Left (Left_Index).V, Right (Right_Index).V)
         then
            return False;
         end if;

         pragma Assert
           (Left_Index <= Left_Live and then Right_Index <= Right_Live);
         Left_Index := Left_Index + 1;
         Right_Index := Right_Index + 1;
      end loop;

      return False;
   end Model_Equal_Except;

   --  Ghost query: determine whether the model contains a key.
   function Model_Contains
     (M : Model_Array;
      K : Key) return Boolean
     is
     (for some I in M'Range => M (I).Present and then M (I).K = K);

   function Model_Index (M : Model_Array; K : Key) return Positive
     with
       Ghost,
       Pre  => Model_Contains (M, K),
       Post => Model_Index'Result in M'Range
               and then M (Model_Index'Result).Present
               and then M (Model_Index'Result).K = K;

   function Model_Index (M : Model_Array; K : Key) return Positive is
   begin
      for I in M'Range loop
         pragma Loop_Invariant
           (if Model_Contains (M, K) then
              (for some J in I .. M'Last =>
                 M (J).Present and then M (J).K = K));
         if M (I).Present and then M (I).K = K then
            return I;
         end if;
      end loop;

      return M'First;
   end Model_Index;

   --  Ghost query: return the value associated with a present key.
   function Model_Value
     (M : Model_Array;
      K : Key) return Value is
     (M (Model_Index (M, K)).V);

   use Legder.Record_Format;

   function Lower_Bound
     (T    : Entry_Array;
      Live : Natural;
      K    : Key) return Natural
   with
     Pre  => Live <= Max_Entries
             and then Model_Ordered (Table_Model (T, Live), Live),
     Post => Lower_Bound'Result in 1 .. Live + 1;

   function Find
     (T    : Entry_Array;
      Live : Natural;
      K    : Key) return Natural
   with
     Pre  => Live <= Max_Entries
             and then Model_Ordered (Table_Model (T, Live), Live),
     Post => Find'Result = 0
             or else
               (Find'Result in 1 .. Live
                and then T (Entry_Index (Find'Result)).Live
                and then T (Entry_Index (Find'Result)).K = K);

   function Free_Slot (Live : Natural) return Natural
   with
     Pre  => Live <= Max_Entries,
     Post => (if Live = Max_Entries
              then Free_Slot'Result = 0
              else Free_Slot'Result = Live + 1);

   function Table_Has_Key
     (T : Entry_Array; Live : Natural; K : Key) return Boolean
     with Ghost;
   function Table_Has_Entry
     (T : Entry_Array; Live : Natural; K : Key; V : Value) return Boolean
     with Ghost;

   procedure Apply
     (T    : in out Entry_Array;
      Live : in out Live_Count;
      R    : Log_Record)
   with
     Pre => Model_Ordered (Table_Model (T, Live), Live),
     Post => Live <= Live'Old + 1
             and then Model_Ordered (Table_Model (T, Live), Live)
             and then Model_Equal_Except
               (Table_Model (T'Old, Live'Old),
                Table_Model (T, Live), Live'Old, Live, R.K)
             and then
               (if R.Kind = Delete then
                   not Table_Has_Key (T, Live, R.K))
             and then
               (if R.Kind = Put
                     and then
                       (Find (T'Old, Live'Old, R.K) /= 0
                        or else Live'Old < Max_Entries)
                then Table_Has_Key (T, Live, R.K)
                     and then Table_Has_Entry (T, Live, R.K, R.V));

   --  Lexicographical key comparison.
   function Key_Less (Left, Right : Key) return Boolean is
      Common_Length : constant Natural :=
        Natural'Min (Left.Length, Right.Length);
   begin
      for I in 1 .. Common_Length loop
         if Left.Bytes (I) < Right.Bytes (I) then
            return True;
         elsif Left.Bytes (I) > Right.Bytes (I) then
            return False;
         end if;
      end loop;

      return Left.Length < Right.Length;
   end Key_Less;

   --  Find the first position where K could be inserted.
   --  Entries from 1 to Live are maintained in sorted order.
   function Lower_Bound
     (T    : Entry_Array;
      Live : Natural;
      K    : Key) return Natural
   is
      Low  : Natural := 1;
      High : Natural := Live + 1;
      Mid  : Natural;
   begin
      while Low < High loop
         pragma Loop_Invariant (Low in 1 .. Live + 1);
         pragma Loop_Invariant (High in 1 .. Live + 1);
         pragma Loop_Invariant (Low <= High);
         pragma Loop_Variant (Decreases => High - Low);

         Mid := Low + (High - Low) / 2;

         if Key_Less (T (Entry_Index (Mid)).K, K) then
            Low := Mid + 1;
         else
            High := Mid;
         end if;
      end loop;

      return Low;
   end Lower_Bound;

   --  Binary search. Returns zero when the key is absent.
   function Find
     (T    : Entry_Array;
      Live : Natural;
      K    : Key) return Natural
   is
      Position : constant Natural := Lower_Bound (T, Live, K);
   begin
      if Position <= Live
        and then T (Entry_Index (Position)).K = K
      then
         return Position;
      end if;

      return 0;
   end Find;

   function Table_Has_Key
     (T : Entry_Array; Live : Natural; K : Key) return Boolean is
     (for some I in Entry_Index =>
        Natural (I) <= Live
        and then T (I).Live
        and then T (I).K = K);

   function Table_Has_Entry
     (T : Entry_Array; Live : Natural; K : Key; V : Value) return Boolean is
     (for some I in Entry_Index =>
        Natural (I) <= Live
        and then T (I).Live
        and then T (I).K = K
        and then Same (T (I).V, V));

   function Has_Key (S : Store; K : Key) return Boolean is
     (Table_Has_Key (S.Table, S.Live, K));

   function Has_Value (S : Store; K : Key; V : Value) return Boolean is
     (Table_Has_Entry (S.Table, S.Live, K, V));

   --  Return the next free position, or zero when full.
   function Free_Slot (Live : Natural) return Natural is
   begin
      if Live < Max_Entries then
         return Live + 1;
      end if;

      return 0;
   end Free_Slot;

   --  Apply one committed record while preserving sorted order.
   procedure Apply
     (T    : in out Entry_Array;
      Live : in out Live_Count;
      R    : Log_Record)
   is
      I : constant Natural := Find (T, Live, R.K);
      Old_Has_Slot : constant Boolean := Live < Max_Entries;
   begin
      case R.Kind is

         when Put =>
            if I /= 0 then

               --  Existing key: update its value.
               T (Entry_Index (I)).V := R.V;
               pragma Assert
                 (T (Entry_Index (I)).Live
                  and then T (Entry_Index (I)).K = R.K
                  and then Same (T (Entry_Index (I)).V, R.V));

            else

               --  New key: insert at its sorted position.
               declare
                  Position : constant Natural :=
                    Lower_Bound (T, Live, R.K);
               begin
                  if Free_Slot (Live) /= 0 then

                     --  Shift entries right to make room.
                     for J in reverse Position .. Live loop
                        pragma Loop_Invariant (J < Max_Entries);
                        T (Entry_Index (J + 1)) :=
                          T (Entry_Index (J));
                     end loop;

                     T (Entry_Index (Position)) :=
                       (Live => True, K => R.K, V => R.V);
                     pragma Assert
                       (T (Entry_Index (Position)).Live
                        and then T (Entry_Index (Position)).K = R.K
                        and then Same
                          (T (Entry_Index (Position)).V, R.V));

                     Live := Live + 1;
                  end if;

                  --  If full during replay, no new slot is available.
               end;
            end if;

         when Delete =>
            if I /= 0 then

               --  Shift following entries left.
               if I < Live then
                  for J in I .. Live - 1 loop
                     T (Entry_Index (J)) :=
                       T (Entry_Index (J + 1));
                  end loop;
               end if;

               T (Entry_Index (Live)).Live := False;
               Live := Live - 1;
            end if;

      end case;

      if R.Kind = Put
        and then (I /= 0 or else Old_Has_Slot)
      then
         pragma Assert (Table_Has_Key (T, Live, R.K));
         pragma Assert (Table_Has_Entry (T, Live, R.K, R.V));
      end if;
   end Apply;

   ----------
   -- Open --
   ----------

   procedure Open (S : out Store; Replayed : out Natural) is
      Recovered_Log : L.State;
      Recovered_Table : Entry_Array := [others => <>];
      Recovered_Live : Live_Count := 0;
      B       : Block;
      R       : Log_Record;
      Valid   : Boolean;
      Seq     : Sequence := 0;
      Head    : L.Position := 0;
   begin
      for I in Block_Index range 0 .. Block_Count loop
         pragma Loop_Invariant (Head = Natural (I));
         pragma Loop_Invariant (Seq = Sequence (Head));
         pragma Loop_Invariant
           (Model_Ordered
              (Table_Model (Recovered_Table, Recovered_Live), Recovered_Live));
         pragma Loop_Invariant (Recovered_Live <= Head);

         Read (I, B);
         Decode (B, R, Valid);

         --  Recover exactly the valid consecutive prefix and replay each
         --  record as it is checked, keeping the recovery state in one loop.
         exit when not Valid or else R.Seq /= Seq + 1;

         Apply (Recovered_Table, Recovered_Live, R);
         Seq := R.Seq;
         Head := Head + 1;
      end loop;

      Recovered_Log :=
        (Head => Head, Last_Seq => Seq, Opened => True);
      Replayed := Natural (Head);
      S.Log := Recovered_Log;
      S.Table := Recovered_Table;
      S.Live := Recovered_Live;
   end Open;

   ---------
   -- Put --
   ---------

   procedure Put
     (S       : in out Store;
      K       : Key;
      V       : Value;
      Success : out Boolean)
   is
   begin
      --  Reject a new key before writing when the table is full.
      if Find (S.Table, S.Live, K) = 0
        and then Free_Slot (S.Live) = 0
      then
         Success := False;
         return;
      end if;

      --  Preserve original commit order.
      L.Append (S.Log, Record_Format.Put, K, V, Success);

      if Success then
         Apply
           (S.Table,
            S.Live,
            (Seq  => S.Log.Last_Seq,
             Kind => Record_Format.Put,
             K    => K,
             V    => V));
      end if;
   end Put;

   ------------
   -- Delete --
   ------------

   procedure Delete
     (S       : in out Store;
      K       : Key;
      Success : out Boolean)
   is
      None : Value;
   begin
      L.Append (S.Log, Record_Format.Delete, K, None, Success);

      if Success then
         Apply
           (S.Table,
            S.Live,
            (Seq  => S.Log.Last_Seq,
             Kind => Record_Format.Delete,
             K    => K,
             V    => None));
      end if;
   end Delete;

   ---------
   -- Get --
   ---------

   procedure Get
     (S     : Store;
      K     : Key;
      V     : out Value;
      Found : out Boolean)
   is
      I : constant Natural := Find (S.Table, S.Live, K);
   begin
      if I = 0 then
         V := (others => <>);
         Found := False;
      else
         V := S.Table (Entry_Index (I)).V;
         Found := True;
      end if;
   end Get;

   -----------
   -- Count --
   -----------

   function Count (S : Store) return Natural is
     (S.Live);

   function Is_Open (S : Store) return Boolean is
     (S.Log.Opened
      and then Model_Ordered (Model_Of (S), S.Live));

end Legder.Store;
