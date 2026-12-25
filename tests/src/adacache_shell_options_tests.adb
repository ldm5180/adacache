with AUnit.Assertions; use AUnit.Assertions;

with Adacache.Shell;         use Adacache.Shell;
with Adacache.Shell.Options; use Adacache.Shell.Options;
with Scratch;

package body Adacache_Shell_Options_Tests is

   use AUnit.Test_Cases.Registration;

   procedure Refuse (Words : Word_List; Says : String) is
      P : constant Parsed := Parse (Words, "/here");
   begin
      Assert (P.Action = Wrong, "refused, for " & Says);
      Assert
        (Scratch.Has (To_String (P.Problem), Says),
         To_String (P.Problem) & " says " & Says);
   end Refuse;

   procedure Test_Run (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      P : constant Parsed :=
        Parse
          (["run",
            "--name",
            "t",
            "--read",
            "a",
            "--read",
            "b",
            "--write",
            "w",
            "--tool",
            "/bin/sh",
            "--env",
            "V",
            "--proc",
            "--expire",
            "8h",
            "--recheck",
            "5",
            "--",
            "bin/t",
            "--name",
            "x"],
           "/here");
   begin
      Assert (P.Action = Run, "run");
      Assert (P.Request.Name = "t", "its name");
      Assert (P.Request.Working_Dir = "/here", "where");
      Assert (P.Request.Reads = ["a", "b"], "both to read");
      Assert (P.Request.Writes = ["w"], "to write");
      Assert (P.Request.Tools = ["/bin/sh"], "the tool");
      Assert (P.Request.Variables = ["V"], "the variable");
      Assert (P.Request.Own_Proc, "its own /proc");
      Assert (P.Expire = "8h" and then P.Recheck = "5", "the settings");
      Assert (P.Request.Command = ["bin/t", "--name", "x"], "the command");
   end Test_Run;

   procedure Test_Wrong (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Refuse ([], "adacache help");
      Refuse (["fly"], "fly");
      Refuse (["run", "--", "t"], "--name");
      Refuse (["run", "--name", "a b", "--", "t"], "a b");
      Refuse (["run", "--name", "t"], "--");
      Refuse (["run", "--name", "t", "--"], "command");
      Refuse (["run", "--name", "t", "--read"], "--read");
      Refuse (["run", "--name", "t", "--name", "u", "--", "t"], "--name");
      Refuse (["run", "--name", "t", "--fast", "--", "t"], "--fast");
      Refuse (["run", "--name", "t", "--save", "d", "--", "t"], "--save");
      Refuse (["run", "--name", "t", "--read", "", "--", "t"], "--read");
      Refuse (["run", "--name", "t", "t"], "'t'");
      Refuse (["why"], "name");
      Refuse (["why", "a", "b"], "b");
      Refuse (["stats", "a b"], "a b");
   end Test_Wrong;

   procedure Test_Others (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Parse (["stats"], "/").Action = Stats, "stats");
      Refuse (["compile"], "--");
      Refuse (["compile", "--"], "--");
      Refuse (["compile", "--root"], "--root");
      Refuse (["compile", "gcc"], "gcc");
      Refuse (["compile", "--only"], "--only");
      Refuse (["config", "--only", "a", "--only", "b"], "--only");
      Refuse (["config"], "--output");
      Refuse (["config", "--output", "x", "y"], "y");
      declare
         P : constant Parsed :=
           Parse (["compile", "--root", "/r", "--", "/gcc", "-c"], "/r/obj");
      begin
         Assert (P.Action = Compile and then P.Root = "/r", "a compile");
         Assert (P.Request.Working_Dir = "/r/obj", "where");
         Assert (P.Request.Command = Word_List'(["/gcc", "-c"]), "of what");
      end;
      declare
         P : constant Parsed :=
           Parse (["config", "--root", "r", "--output", "o"], "/top");
      begin
         Assert (P.Action = Config and then P.Root = "/top/r", "its root");
         Assert (P.Only = "", "every folder");
         Assert (P.Output = "/top/o", "and its place, both whole");
      end;
      Assert (Parse (["stats", "t"], "/").Request.Name = "t", "of one");
      Assert (Parse (["why", "t"], "/").Action = Why, "why");
      Assert (Parse (["clear"], "/").Action = Clear, "clear");
      Assert (Parse (["clear", "t"], "/").Request.Name = "t", "one");
      Assert (Parse (["help"], "/").Action = Help, "help");
      Assert (Parse (["--help"], "/").Action = Help, "--help");
      Assert (Parse (["version"], "/").Action = Version, "version");
      Assert (Parse (["--version"], "/").Action = Version, "--version");
   end Test_Others;

   overriding
   procedure Register_Tests (T : in out Test) is
   begin
      Register_Routine
        (T,
         Test_Run'Access,
         "each option goes to its place, and the command after --");
      Register_Routine
        (T,
         Test_Wrong'Access,
         "a command line that is wrong is refused, and why is said");
      Register_Routine
        (T, Test_Others'Access, "the other actions, with a name or without");
   end Register_Tests;

   overriding
   function Name (T : Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Adacache.Shell.Options");
   end Name;

end Adacache_Shell_Options_Tests;
