package body Adacache.Switches
  with SPARK_Mode
is

   subtype Letter is Character
   with Static_Predicate => Letter in 'a' .. 'z' | 'A' .. 'Z';

   subtype Digit is Character range '0' .. '9';

   --  Word is Head and then one character or more, each one allowed.
   function Has_Tail
     (Word, Head : String; Digit_Too : Boolean; Marks : String) return Boolean
   is (Starts (Word, Head)
       and then (for all I in Word'First + Head'Length .. Word'Last =>
                   Word (I) in Letter
                   or else (Digit_Too and then Word (I) in Digit)
                   or else (for some M of Marks => M = Word (I))))
   with Pre => Word'First = 1 and then Head'First = 1;

   --  Code generation, debug information and the checks compiled in.
   function Is_General (Word : String) return Boolean
   is (Word
       in "-c"
        | "-g"
        | "-g0"
        | "-g1"
        | "-g2"
        | "-g3"
        | "-pipe"
        | "-O"
        | "-O0"
        | "-O1"
        | "-O2"
        | "-O3"
        | "-Os"
        | "-Og"
        | "-Oz"
        | "-fPIC"
        | "-fpic"
        | "-fPIE"
        | "-fpie"
        | "-ffunction-sections"
        | "-fdata-sections"
        | "-fno-strict-aliasing"
        | "-fomit-frame-pointer"
        | "-fno-omit-frame-pointer"
        | "-fno-inline"
        | "-fstack-check"
        | "-fstack-protector-strong"
        | "-m64"
        | "-mtune=generic"
        | "-march=x86-64"
        | "-march=x86-64-v2"
        | "-march=x86-64-v3"
        | "-march=x86-64-v4");

   --  GNAT's own that are one fixed word.
   function Is_Of_Gnat (Word : String) return Boolean
   is (Word
       in "-gnatA"
        | "-gnata"
        | "-gnatE"
        | "-gnatf"
        | "-gnatn"
        | "-gnatn1"
        | "-gnatn2"
        | "-gnatN"
        | "-gnato"
        | "-gnato0"
        | "-gnato1"
        | "-gnato11"
        | "-gnato12"
        | "-gnato13"
        | "-gnato2"
        | "-gnato21"
        | "-gnato22"
        | "-gnato23"
        | "-gnato3"
        | "-gnato31"
        | "-gnato32"
        | "-gnato33"
        | "-gnatp"
        | "-gnatQ"
        | "-gnatU"
        | "-gnat83"
        | "-gnat95"
        | "-gnat05"
        | "-gnat12"
        | "-gnat2005"
        | "-gnat2012"
        | "-gnat2020"
        | "-gnat2022"
        | "-gnatX"
        | "-gnatX0"
        | "-gnatWh"
        | "-gnatWu"
        | "-gnatWs"
        | "-gnatWe"
        | "-gnatW8"
        | "-gnatWb"
        | "-gnaty"
        | "-gnatiw");

   --  A path ending in a GNAT source's extension, with a name before it.
   function Is_Source (Word : String) return Boolean
   is (Word'Length > 4
       and then Word (Word'First) /= '-'
       and then Word (Word'First) /= '@'
       and then Word (Word'Last - 4) /= '/'
       and then Word (Word'Last - 3 .. Word'Last) in ".adb" | ".ads")
   with Pre => Word'First = 1;

   -----------
   -- Judge --
   -----------

   function Judge (Word : String) return Kind is
   begin
      if Is_General (Word)
        or else Is_Of_Gnat (Word)
        or else Has_Tail (Word, "-gnatw", Digit_Too => False, Marks => "._")
        or else Has_Tail (Word, "-gnatV", Digit_Too => False, Marks => "")
        or else Has_Tail (Word, "-gnaty", Digit_Too => True, Marks => "+-")
      then
         return Plain;
      elsif Word = "-x" then
         return Language;
      elsif Starts (Word, Config_Head) then
         return Config_File;
      elsif Starts (Word, Mapping_Head) then
         return Mapping_File;
      elsif Starts (Word, Folder_Head) and then Word /= "-I-" then
         return Folder;
      elsif Is_Source (Word) then
         return Source;
      else
         return Refused;
      end if;
   end Judge;

   ----------
   -- Take --
   ----------

   procedure Take (So_Far : in out Command; Word : String; K : out Kind) is
   begin
      if So_Far.Language_Next then
         K := (if Word = "ada" then Plain else Refused);
         So_Far.Language_Next := False;
         So_Far.Is_Ada := K = Plain;
      else
         K := Judge (Word);
      end if;
      case K is
         when Plain                               =>
            So_Far.Compiles := So_Far.Compiles or else Word = "-c";
            So_Far.Skips_Local := So_Far.Skips_Local or else Word = "-gnatA";

         when Language                            =>
            So_Far.Language_Next := True;

         when Source                              =>
            So_Far.Sources := (if So_Far.Sources = None then One else More);

         when Refused                             =>
            So_Far.Strange := True;

         when Config_File | Mapping_File | Folder =>
            null;
      end case;
   end Take;

end Adacache.Switches;
