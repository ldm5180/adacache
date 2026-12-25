with AUnit.Assertions; use AUnit.Assertions;

with Adacache.Shell;    use Adacache.Shell;
with Adacache.Switches; use Adacache.Switches;

package body Adacache_Switches_Tests is

   use AUnit.Test_Cases.Registration;

   function Is_One (Words : Word_List) return Boolean is
      So_Far : Command;
      K      : Kind;
   begin
      for Word of Words loop
         Take (So_Far, Word, K);
      end loop;
      return Is_One_Compile (So_Far);
   end Is_One;

   Usual : constant Word_List :=
     ["-c", "-x", "ada", "-gnatA", "-g", "-O2", "/top/src/a.adb"];

   procedure Test_Words (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      for Word of
        Word_List'
          (["-g",
            "-O0",
            "-Og",
            "-gnatn",
            "-gnatwa",
            "-gnatw.X",
            "-gnaty",
            "-gnaty3",
            "-gnaty-d",
            "-gnatyM99",
            "-gnatVa",
            "-gnatW8",
            "-gnat2022",
            "-ffunction-sections",
            "-march=x86-64"])
      loop
         Assert (Judge (Word) = Plain, Word);
      end loop;
      Assert (Judge ("-gnatec=/p") = Config_File, "pragmas");
      Assert (Judge ("-gnatem=/p") = Mapping_File, "a mapping");
      Assert (Judge ("-I/src") = Folder, "a source folder");
      Assert (Judge ("a.adb") = Source, "a body");
      Assert (Judge ("/x/a.ads") = Source, "a spec");
   end Test_Words;

   --  Each could change the object by something that is not in the key, or
   --  write a file that would not be stored.
   procedure Test_Refused (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      for Word of
        Word_List'
          (["",
            "-",
            "-march=native",
            "-mtune=native",
            "-fprofile-arcs",
            "-ftest-coverage",
            "-fprofile-use=/p",
            "-fdump-tree-all",
            "-fstack-usage",
            "-fcallgraph-info",
            "-save-temps",
            "-specs=/p",
            "-B/p",
            "-o",
            "-I",
            "-I-",
            "-gnatec=",
            "-gnatem=",
            "-gnatep=/p",
            "-gnatet=/p",
            "-gnateI2",
            "-gnatR3s",
            "-gnatG",
            "-gnatc",
            "-gnats",
            "-gnatW",
            "-gnatWx",
            "-gnaty=/p",
            "-gnatw a",
            "--RTS=/p",
            "@/p",
            "a.c",
            ".adb",
            "-a.adb",
            "-gnatzz"])
      loop
         Assert (Judge (Word) = Refused, "'" & Word & "'");
      end loop;
   end Test_Refused;

   procedure Test_Command (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Word_List;
   begin
      Assert (Is_One (Usual), "a compile as gprbuild asks for it");
      for Needed of Word_List'(["-c", "-gnatA", "-x", "/top/src/a.adb"]) loop
         declare
            Less : Word_List := Usual;
         begin
            Less.Delete (Less.Find_Index (Needed));
            Assert (not Is_One (Less), "without " & Needed);
         end;
      end loop;
      Assert (not Is_One (Usual & Word_List'(["b.adb"])), "two units");
      Assert (not Is_One (Usual & Word_List'(["-odd"])), "a strange switch");
      Assert (not Is_One (Usual & Word_List'(["-x"])), "a language to come");
      Assert (not Is_One (Usual & Word_List'(["-x", "c"])), "another one");
      Assert (not Is_One ([]), "nothing");
   end Test_Command;

   overriding
   procedure Register_Tests (T : in out Test) is
   begin
      Register_Routine (T, Test_Words'Access, "the switches it knows");
      Register_Routine (T, Test_Refused'Access, "all others are refused");
      Register_Routine (T, Test_Command'Access, "one compile of one unit");
   end Register_Tests;

   overriding
   function Name (T : Test) return AUnit.Message_String
   is (AUnit.Format ("Adacache.Switches"));

end Adacache_Switches_Tests;
