--  Everything a command's result may depend on: found, hashed, and put in
--  the box.  What is in the box is in the key, by content.

with Ada.Containers.Vectors;

with Adacache.Records;
with Adacache.Shell.Boxes;

package Adacache.Shell.Inputs is

   --  What was asked for on the command line.
   type Request is record
      Name        : Text;
      Working_Dir : Text;
      Command     : Word_List;
      Reads       : Word_List;  --  files and folders to show
      Tools       : Word_List;  --  programs to show, with their libraries
      Writes      : Word_List;  --  folders to write in, empty at the start
      Variables   : Word_List;  --  names to pass through
      Own_Proc    : Boolean := False;  --  to show its own processes
   end record;

   type Item is record
      Kind        : Records.Kind;
      Name, Value : Text;
   end record;

   package Item_Lists is new Ada.Containers.Vectors (Positive, Item);

   type Gathered is record
      Ok      : Boolean := False;
      Problem : Text;                --  why not, naming the input
      Items   : Item_Lists.Vector;
      Key     : Digest_Text := [others => '0'];
      Stamp   : Digest_Text := [others => '0'];
      Box     : Boxes.Box;           --  all but where it writes
      Writes  : Word_List;           --  the places it may write, absolute
   end record;

   function Gather (R : Request) return Gathered;

   --  Whether nothing was changed between two gatherings, not even to be
   --  put back.
   function Unchanged (Before, After : Gathered) return Boolean
   is (Before.Ok
       and then After.Ok
       and then Before.Key = After.Key
       and then Before.Stamp = After.Stamp);

end Adacache.Shell.Inputs;
