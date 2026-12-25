--  The words of a GNAT compile: which of them adacache knows the meaning of.
--  A word it does not know could change the object by something that is not
--  in the key, or make a file that would not be stored.

package Adacache.Switches
  with Pure, SPARK_Mode
is

   type Kind is
     (Plain,         --  all it does is in the word itself
      Language,      --  -x, whose value is the next word
      Config_File,   --  -gnatec= and a file of pragmas
      Mapping_File,  --  -gnatem= and a file saying where units are
      Folder,        --  -I and a folder of sources
      Source,        --  the unit to compile
      Refused);      --  anything else

   Config_Head  : constant String := "-gnatec=";
   Mapping_Head : constant String := "-gnatem=";
   Folder_Head  : constant String := "-I";

   function Starts (Word, Head : String) return Boolean
   is (Word'Length > Head'Length
       and then Word (Word'First .. Word'First + (Head'Length - 1)) = Head)
   with Pre => Word'First = 1 and then Head'First = 1;

   function Judge (Word : String) return Kind
   with
     Pre  => Word'First = 1,
     Post =>
       (case Judge'Result is
          when Config_File  => Starts (Word, Config_Head),
          when Mapping_File => Starts (Word, Mapping_Head),
          when Folder       => Starts (Word, Folder_Head),
          when others       => True);

   --  A command so far, less the compiler's own name.
   type Command is private;

   procedure Take (So_Far : in out Command; Word : String; K : out Kind)
   with Pre => Word'First = 1;

   --  It compiles one Ada unit, reads no gnat.adc from the folder it runs in
   --  (-gnatA), and every word of it is known.
   function Is_One_Compile (C : Command) return Boolean;

private

   type Count is (None, One, More);

   type Command is record
      Compiles, Skips_Local : Boolean := False;
      Is_Ada, Language_Next : Boolean := False;
      Strange               : Boolean := False;
      Sources               : Count := None;
   end record;

   function Is_One_Compile (C : Command) return Boolean
   is (C.Compiles
       and then C.Skips_Local
       and then C.Is_Ada
       and then not C.Language_Next
       and then not C.Strange
       and then C.Sources = One);

end Adacache.Switches;
