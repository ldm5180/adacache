--  What a compile asks for: its words read, and hashed with all that says
--  where the compiler will look for sources.

with Ada.Containers.Indefinite_Hashed_Maps;
with Ada.Strings.Hash;

with Adacache.Shell.Compilers;

package Adacache.Shell.Asks is

   package Path_Maps is new
     Ada.Containers.Indefinite_Hashed_Maps
       (String,
        String,
        Ada.Strings.Hash,
        "=");

   type Ask is record
      Ok          : Boolean := False;
      Problem     : Text;            --  why not
      Key         : Digest_Text := [others => '0'];
      Root        : Text;            --  "" when there is none
      Unit        : Text;            --  the source's name, "a-b.adb"
      Stem        : Text;            --  less its extension
      Environment : Word_List;       --  all the compiler is to see
      Places      : Path_Maps.Map;   --  a source's path by its name
      Folders     : Word_List;       --  where the others are, first to last
   end record;

   --  Root is "" when there is none.
   function Read
     (Root, Working_Dir : String;
      Command           : Word_List;
      Compiler          : Compilers.Compiler) return Ask;

   --  The file the compiler finds for a source's name, "" for none.  A path
   --  from the root is that file.
   function Place_Of (A : Ask; Name : String) return String;

end Adacache.Shell.Asks;
