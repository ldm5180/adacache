with AUnit.Assertions; use AUnit.Assertions;

with Adacache.Shell;           use Adacache.Shell;
with Adacache.Shell.Processes; use Adacache.Shell.Processes;
with Scratch;                  use Scratch;

package body Adacache_Shell_Processes_Tests is

   use AUnit.Test_Cases.Registration;

   function Ran (Top, Script : String) return Integer
   is (Run
         ("/bin/sh",
          ["sh", "-c", Script],
          ["PATH=/usr/bin:/bin"],
          Top & "/out",
          Top & "/err",
          False));

   procedure Test_Exit_Codes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Top : constant String := Fresh;
   begin
      Assert (Ran (Top, "exit 0") = 0, "0");
      Assert (Ran (Top, "exit 1") = 1, "1");
      Assert (Ran (Top, "exit 255") = 255, "255");
      Assert (Ran (Top, "kill -9 $$") = 128 + 9, "killed");
      Assert
        (Run ("/none", ["/none"], [], Top & "/out", Top & "/err", False)
         = Not_Started,
         "no such program");
   end Test_Exit_Codes;

   procedure Test_Streams (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Top  : constant String := Fresh;
      Code : constant Integer := Ran (Top, "echo a; echo b >&2; cat");
   begin
      Assert (Code = 0, "cat finds an empty input");
      Assert (Text_Of (Top & "/out") = "a" & ASCII.LF, "output");
      Assert (Text_Of (Top & "/err") = "b" & ASCII.LF, "error output");
   end Test_Streams;

   procedure Test_Environment (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Top  : constant String := Fresh;
      Code : constant Integer :=
        Run
          ("/usr/bin/env",
           ["env"],
           ["A=1", "B=two words"],
           Top & "/out",
           Top & "/err",
           False);
   begin
      Assert (Code = 0, "it ran");
      Assert
        (Text_Of (Top & "/out") = "A=1" & ASCII.LF & "B=two words" & ASCII.LF,
         "two variables");
   end Test_Environment;

   overriding
   procedure Register_Tests (T : in out Test) is
   begin
      Register_Routine
        (T,
         Test_Exit_Codes'Access,
         "the exit code comes back, a signal as 128 and more");
      Register_Routine
        (T,
         Test_Streams'Access,
         "each stream goes to its file, and nothing comes in");
      Register_Routine
        (T,
         Test_Environment'Access,
         "the environment is the one given and no more");
   end Register_Tests;

   overriding
   function Name (T : Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Adacache.Shell.Processes");
   end Name;

end Adacache_Shell_Processes_Tests;
