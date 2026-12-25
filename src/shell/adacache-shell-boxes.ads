--  The sandbox: what bwrap is asked for.  It begins with nothing in it, so a
--  command sees what is put there and no more.

with Ada.Containers.Vectors;

package Adacache.Shell.Boxes is

   --  Source, a real path, seen in the box at Place.
   type Bind is record
      Source, Place : Text;
   end record;

   package Bind_Lists is new Ada.Containers.Vectors (Positive, Bind);

   type Box is record
      Working_Dir : Text;
      Program     : Text;                --  its place in the box
      Command     : Word_List;           --  its name and arguments
      Shown       : Bind_Lists.Vector;   --  to read only
      Writable    : Bind_Lists.Vector;
      Variables   : Word_List;           --  NAME=VALUE
      Own_Proc    : Boolean := False;    --  /proc, less what is hidden
      Hidden      : Bind_Lists.Vector;   --  files there that cannot be read
      Emptied     : Word_List;           --  folders there
   end record;

   --  What every box is asked for, before what is in this one.
   function Fixed_Options return Word_List;

   --  bwrap's arguments, less its own name.
   function Arguments (B : Box) return Word_List;

   --  Whether one of two absolute paths holds the other.
   function Overlap (A, B : String) return Boolean;

   --  bwrap's own path, "" when it is not installed.
   function Program return String;

   --  Whether a box can be made here at all: it is tried.
   function Works return Boolean;

end Adacache.Shell.Boxes;
