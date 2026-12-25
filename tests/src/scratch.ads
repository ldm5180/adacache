--  What the shell's tests stand on: fresh folders under the runner's object
--  folder, and small ways to fill them.

with Adacache.Shell;

package Scratch is

   --  A new empty folder, by its absolute path.
   function Fresh return String;

   --  Everything Fresh ever made, gone.
   procedure Clear;

   procedure Put (Path, Text : String; Mode : Natural);
   procedure Append (Path, Text : String);

   --  Text in the file, and its last-modified time as it was.
   procedure Put_Keeping_Time (Path, Text : String);

   --  As if last used years ago.
   procedure Age (Path : String);

   --  Anyone may write in it.
   procedure Open_Up (Path : String);

   procedure Link (Path, Target : String);
   procedure Copy_Program (From, To : String);

   function Text_Of (Path : String) return String;

   procedure Set_It (Name, Value : String);
   procedure Unset_It (Name : String);

   --  The words, a blank around each.
   function Joined (Words : Adacache.Shell.Word_List) return String;
   function Has (Text, Part : String) return Boolean;

end Scratch;
