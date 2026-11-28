with Ada.Directories;
with Ada.Strings.Unbounded;
with Interfaces.C;
with Interfaces.C.Strings;
with System;

package body Legder.File_Device with SPARK_Mode => Off is

   use type Interfaces.C.int;
   use type Interfaces.C.long_long;
   use type Interfaces.C.unsigned;
   use type Interfaces.C.Strings.chars_ptr;

   use Ada.Strings.Unbounded;

   function C_Open
     (Path : Interfaces.C.Strings.chars_ptr;
      Create_New : Interfaces.C.int) return Interfaces.C.int;
   pragma Import (C, C_Open, "legder_open_device");

   function C_Size return Interfaces.C.long_long;
   pragma Import (C, C_Size, "legder_device_size");

   function C_Read_Block
     (Index : Interfaces.C.unsigned;
      Data  : System.Address) return Interfaces.C.int;
   pragma Import (C, C_Read_Block, "legder_read_block");

   function C_Write_Block
     (Index : Interfaces.C.unsigned;
      Data  : System.Address) return Interfaces.C.int;
   pragma Import (C, C_Write_Block, "legder_write_block");

   function C_Sync return Interfaces.C.int;
   pragma Import (C, C_Sync, "legder_sync_device");

   function C_Close return Interfaces.C.int;
   pragma Import (C, C_Close, "legder_close_device");

   Device_Path : Unbounded_String;
   Is_Open     : Boolean := False;

   File_Size : constant Interfaces.C.long_long :=
     Interfaces.C.long_long (Block_Count + 1) * 512;

   procedure Check_Result (Result : Interfaces.C.int; Message : String) is
   begin
      if Result /= 0 then
         raise Program_Error with Message;
      end if;
   end Check_Result;

   procedure With_C_Path
     (Path : String;
      Create_New : Boolean)
   is
      Path_C : Interfaces.C.Strings.chars_ptr :=
        Interfaces.C.Strings.New_String (Path);
      Result : Interfaces.C.int;
   begin
      Result := C_Open (Path_C, (if Create_New then 1 else 0));
      Interfaces.C.Strings.Free (Path_C);
      Path_C := Interfaces.C.Strings.Null_Ptr;
      Check_Result (Result, "Unable to open device file");
   exception
      when others =>
         if Path_C /= Interfaces.C.Strings.Null_Ptr then
            Interfaces.C.Strings.Free (Path_C);
         end if;
         raise;
   end With_C_Path;

   procedure Initialize (Path : String) is
      Erased : constant Legder.Block := [others => 16#FF#];
      Temp_Path : constant String := Path & ".initializing";
   begin
      if Is_Open then
         Close;
      end if;

      Device_Path := To_Unbounded_String (Path);

      if Ada.Directories.Exists (Path) then
         With_C_Path (Path, Create_New => False);
      else
         if Ada.Directories.Exists (Temp_Path) then
            Ada.Directories.Delete_File (Temp_Path);
         end if;

         With_C_Path (Temp_Path, Create_New => True);
         for I in Legder.Block_Index range 0 .. Block_Count loop
            Check_Result
              (C_Write_Block
                 (Interfaces.C.unsigned (I), Erased'Address),
               "Unable to initialize device file block");
         end loop;
         Check_Result (C_Sync, "Unable to synchronize initialized device file");
         Check_Result (C_Close, "Unable to close initialized device file");

         Ada.Directories.Rename (Temp_Path, Path);
         With_C_Path (Path, Create_New => False);
      end if;

      if C_Size /= File_Size then
         Check_Result (C_Close, "Unable to close invalid device file");
         raise Program_Error with "Invalid device file size";
      end if;

      Is_Open := True;
   exception
      when others =>
         if not Is_Open then
            --  A failed initialization must not leave the C descriptor open.
            declare
               Ignored : constant Interfaces.C.int := C_Close;
               pragma Unreferenced (Ignored);
            begin
               null;
            end;
         end if;
         raise;
   end Initialize;

   procedure Read
     (Index : Legder.Block_Index;
      Data  : out Legder.Block)
   is
   begin
      if not Is_Open then
         raise Program_Error with "File device is not initialized";
      end if;

      if Index > Block_Count then
         raise Program_Error with "File device block index out of range";
      end if;

      Check_Result
        (C_Read_Block (Interfaces.C.unsigned (Index), Data'Address),
         "File device read failed or returned a short block");
   end Read;

   procedure Write
     (Index : Legder.Block_Index;
      Data  : Legder.Block)
   is
   begin
      if not Is_Open then
         raise Program_Error with "File device is not initialized";
      end if;

      if Index > Block_Count then
         raise Program_Error with "File device block index out of range";
      end if;

      Check_Result
        (C_Write_Block (Interfaces.C.unsigned (Index), Data'Address),
         "File device write failed");
   end Write;

   procedure Sync is
   begin
      if not Is_Open then
         raise Program_Error with "File device is not initialized";
      end if;

      Check_Result (C_Sync, "File synchronization failed");
   end Sync;

   procedure Close is
   begin
      if Is_Open then
         Check_Result (C_Close, "Unable to close file device");
         Is_Open := False;
      end if;
   end Close;

end Legder.File_Device;
