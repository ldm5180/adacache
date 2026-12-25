--  What touches the world: files, processes, the sandbox, the clock.  Its
--  units gather facts and carry out verdicts; they decide nothing.

with Ada.Containers.Indefinite_Vectors;
with Ada.Strings.Unbounded;

with Adacache.Names;

package Adacache.Shell is

   subtype Text is Ada.Strings.Unbounded.Unbounded_String;

   function "+" (Source : String) return Text
   renames Ada.Strings.Unbounded.To_Unbounded_String;

   function To_String (Source : Text) return String
   renames Ada.Strings.Unbounded.To_String;

   function "=" (Left, Right : Text) return Boolean
   renames Ada.Strings.Unbounded."=";

   function "=" (Left : Text; Right : String) return Boolean
   renames Ada.Strings.Unbounded."=";

   package Word_Lists is new
     Ada.Containers.Indefinite_Vectors (Positive, String);

   subtype Word_List is Word_Lists.Vector;

   function "=" (Left, Right : Word_List) return Boolean
   renames Word_Lists."=";

   subtype Digest_Text is String (1 .. Names.Digest_Length);

end Adacache.Shell;
