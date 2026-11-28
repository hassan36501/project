with Ada.Command_Line;
with Ada.Directories;
with Ada.Text_IO;
with Ada.Strings.Unbounded;
with Legder;
with Legder.File_Device;
with Legder.Store;

procedure File_Device_Crash_Driver is
   use Ada.Strings.Unbounded;

   package Dev renames Legder.File_Device;

   Mode        : Unbounded_String;
   Marker_Path : Unbounded_String;

   procedure Test_Sync is
      procedure Pause_At_Marker is
         Marker : Ada.Text_IO.File_Type;
      begin
         Ada.Text_IO.Create
           (Marker,
            Ada.Text_IO.Out_File,
            To_String (Marker_Path));
         Ada.Text_IO.Put_Line (Marker, "ready");
         Ada.Text_IO.Close (Marker);
         loop
            delay 0.1;
         end loop;
      end Pause_At_Marker;
   begin
      if To_String (Mode) = "before-sync" then
         Pause_At_Marker;
      end if;

      Dev.Sync;

      if To_String (Mode) = "after-sync" then
         Pause_At_Marker;
      end if;
   end Test_Sync;

   package KV is new Legder.Store
     (Dev.Block_Count, Dev.Read, Dev.Write, Test_Sync);

   function K (Text : String) return Legder.Key is
      Result : Legder.Key;
   begin
      Result.Length := Text'Length;
      for I in Text'Range loop
         Result.Bytes (I - Text'First + 1) :=
           Legder.Byte (Character'Pos (Text (I)));
      end loop;
      return Result;
   end K;

   function V (Text : String) return Legder.Value is
      Result : Legder.Value;
   begin
      Result.Length := Text'Length;
      for I in Text'Range loop
         Result.Bytes (I - Text'First + 1) :=
           Legder.Byte (Character'Pos (Text (I)));
      end loop;
      return Result;
   end V;

   procedure Require (Condition : Boolean; Message : String) is
   begin
      if not Condition then
         raise Program_Error with Message;
      end if;
   end Require;

   procedure Put_Required
     (S : in out KV.Store;
      Key : Legder.Key;
      Value : Legder.Value)
   is
      Success : Boolean;
   begin
      KV.Put (S, Key, Value, Success);
      Require (Success, "Put failed");
   end Put_Required;

   procedure Verify (Expect_Pending : Boolean) is
      S       : KV.Store;
      Replayed : Natural;
      Value    : Legder.Value;
      Found    : Boolean;
   begin
      KV.Open (S, Replayed);
      KV.Get (S, K ("baseline"), Value, Found);
      Require (Found and then Legder.Same (Value, V ("kept")),
               "Baseline was not recovered");

      KV.Get (S, K ("pending"), Value, Found);
      if Found then
         Require
           (Legder.Same (Value, V ("maybe")),
            "Recovered pending value is incorrect");
      end if;
      if Expect_Pending then
         Require (Found, "Synchronized Put was not recovered");
      end if;

      Ada.Text_IO.Put_Line
        ("Recovered " & Replayed'Image & " records; pending found="
         & Found'Image);
      Dev.Close;
   end Verify;

   Success  : Boolean;
   Replayed : Natural;
begin
   if Ada.Command_Line.Argument_Count < 2 then
      raise Program_Error with "Expected mode and marker path arguments";
   end if;

   Mode := To_Unbounded_String (Ada.Command_Line.Argument (1));
   Marker_Path := To_Unbounded_String (Ada.Command_Line.Argument (2));

   if Ada.Directories.Exists (To_String (Marker_Path)) then
      Ada.Directories.Delete_File (To_String (Marker_Path));
   end if;

   if To_String (Mode) = "prepare" then
      if Ada.Directories.Exists ("crash-test.dat") then
         Ada.Directories.Delete_File ("crash-test.dat");
      end if;
      Dev.Initialize ("crash-test.dat");
      declare
         S : KV.Store;
      begin
         KV.Open (S, Replayed);
         Put_Required (S, K ("baseline"), V ("kept"));
      end;
      Dev.Close;
   elsif To_String (Mode) = "before-sync"
     or else To_String (Mode) = "after-sync"
   then
      Dev.Initialize ("crash-test.dat");
      declare
         S : KV.Store;
      begin
         KV.Open (S, Replayed);
         KV.Put (S, K ("pending"), V ("maybe"), Success);
         Require (Success, "Put did not reach the Sync hook");
      end;
   elsif To_String (Mode) = "verify-before" then
      Dev.Initialize ("crash-test.dat");
      Verify (Expect_Pending => False);
   elsif To_String (Mode) = "verify-after" then
      Dev.Initialize ("crash-test.dat");
      Verify (Expect_Pending => True);
   else
      raise Program_Error with "Unknown crash-test mode";
   end if;
end File_Device_Crash_Driver;
