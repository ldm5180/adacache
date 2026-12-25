with Ada.Command_Line;
with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with AUnit.Assertions;
with GNAT.OS_Lib;
with Interfaces.C; use Interfaces.C;

with Adacache.Shell.Files;
with Adacache.Shell.Processes;

package body Scratch is

   package OS renames GNAT.OS_Lib;

   function C_Chmod (Path : char_array; Mode : unsigned) return int
   with Import, Convention => C, External_Name => "chmod";

   function C_Symlink (Target, Path : char_array) return int
   with Import, Convention => C, External_Name => "symlink";

   --  tests/bin/<mode>/test_runner: each mode its own.
   Root : constant String :=
     Ada.Directories.Full_Name
       (Ada.Directories.Containing_Directory (Ada.Command_Line.Command_Name))
     & "/scratch";

   Made : Natural := 0;

   procedure Clear is
      Ok : Boolean;
   begin
      Adacache.Shell.Files.Remove_Tree (Root, Ok);
      AUnit.Assertions.Assert (Ok, Root & " can be removed");
   end Clear;

   function Fresh return String is
      Number : constant String := Made'Image;
      Path   : constant String :=
        Root & "/" & Number (Number'First + 1 .. Number'Last);
   begin
      Made := Made + 1;
      Ada.Directories.Create_Path (Path);
      return Path;
   end Fresh;

   procedure Write (File : OS.File_Descriptor; Text : String) is
   begin
      AUnit.Assertions.Assert
        (Text = ""
         or else OS.Write (File, Text'Address, Text'Length) = Text'Length,
         "written");
      OS.Close (File);
   end Write;

   procedure Put (Path, Text : String; Mode : Natural) is
   begin
      Write (OS.Create_File (Path, OS.Binary), Text);
      AUnit.Assertions.Assert
        (C_Chmod (To_C (Path), unsigned (Mode)) = 0, Path & " has its mode");
   end Put;

   procedure Append (Path, Text : String) is
   begin
      Write (OS.Open_Append (Path, OS.Binary), Text);
   end Append;

   procedure Shell_Out (Script : String) is
   begin
      AUnit.Assertions.Assert
        (Adacache.Shell.Processes.Run
           ("/bin/sh",
            ["sh", "-c", Script],
            ["PATH=/usr/bin:/bin"],
            "/dev/null",
            "/dev/null",
            False)
         = 0,
         Script);
   end Shell_Out;

   procedure Put_Keeping_Time (Path, Text : String) is
   begin
      Shell_Out ("touch -r '" & Path & "' '" & Path & ".time'");
      Write (OS.Open_Read_Write (Path, OS.Binary), Text);
      Shell_Out ("touch -r '" & Path & ".time' '" & Path & "'");
   end Put_Keeping_Time;

   procedure Age (Path : String) is
   begin
      Shell_Out ("touch -d 2001-01-01 '" & Path & "'");
   end Age;

   procedure Open_Up (Path : String) is
   begin
      Shell_Out ("chmod 777 '" & Path & "'");
   end Open_Up;

   procedure Link (Path, Target : String) is
   begin
      AUnit.Assertions.Assert
        (C_Symlink (To_C (Target), To_C (Path)) = 0, Path & " is a link");
   end Link;

   procedure Copy_Program (From, To : String) is
   begin
      Shell_Out ("cp -L '" & From & "' '" & To & "'");
   end Copy_Program;

   function Text_Of (Path : String) return String is
      use type Adacache.Shell.Files.Text_Access;
      Text : Adacache.Shell.Files.Text_Access;
      Ok   : Boolean;
   begin
      Adacache.Shell.Files.Read_Whole (Path, 2**20, Text, Ok);
      AUnit.Assertions.Assert (Ok and then Text /= null, Path & " reads");
      return Text.all;
   end Text_Of;

   procedure Set_It (Name, Value : String)
   renames Ada.Environment_Variables.Set;

   procedure Unset_It (Name : String) renames Ada.Environment_Variables.Clear;

   function Joined (Words : Adacache.Shell.Word_List) return String is
      use Ada.Strings.Unbounded;
      Result : Unbounded_String := To_Unbounded_String (" ");
   begin
      for Word of Words loop
         Append (Result, Word & " ");
      end loop;
      return To_String (Result);
   end Joined;

   function Has (Text, Part : String) return Boolean
   is (Ada.Strings.Fixed.Index (Text, Part) > 0);

end Scratch;
