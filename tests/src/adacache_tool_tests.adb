with AUnit.Assertions; use AUnit.Assertions;

with Ada.Directories;

with Adacache.Shell;       use Adacache.Shell;
with Adacache.Shell.Files; use Adacache.Shell.Files;
with Scratch;              use Scratch;
with Tool_Runs;            use Tool_Runs;

package body Adacache_Tool_Tests is

   use AUnit.Test_Cases.Registration;

   procedure Test_Pass (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      B : constant Bench := New_Bench;
   begin
      Expect (B, ["print", "hello"], Code => 0, Output => "hello");
      Expect_Said (B, "stored");
      Expect (B, ["print", "hello"], Code => 0, Output => "hello");
      Expect_Said (B, "would have been skipped");
      Expect (B, ["print", "bye"], Code => 0, Output => "bye");
      Expect_Said (B, "stored");
   end Test_Pass;

   procedure Test_Exit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      B : constant Bench := New_Bench;
   begin
      Expect (B, ["exit", "0"], Code => 0);
      Expect (B, ["exit", "7"], Code => 7);
      Expect (B, ["exit", "7"], Code => 7);
      Expect_Said (B, "not stored");
   end Test_Exit;

   procedure Test_Reads (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      B : constant Bench := New_Bench;
   begin
      Put (Top_Dir (B) & "/data/in", "in", 8#644#);
      Put (Top_Dir (B) & "/secret", "s", 8#644#);
      Expect (B, ["read", "data/in"], Code => 0, Output => "in");
      Expect (B, ["read", "secret"], Code => 1);
      Expect (B, ["read", "/etc/passwd"], Code => 1);
      Expect (B, ["read", "/proc/uptime"], Code => 1);
      Expect (B, ["read", "/usr/bin/env"], Code => 1);
   end Test_Reads;

   procedure Test_Own_Proc (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      B : Bench := New_Bench;
   begin
      Expect (B, ["see", "/proc/self/statm"], Code => 1);
      B.Own_Proc := True;
      Expect (B, ["see", "/proc/self/statm"], Code => 0);
      Expect (B, ["see", "/proc/uptime"], Code => 1);
      Expect (B, ["see", "/proc/loadavg"], Code => 1);
      Expect (B, ["see", "/proc/sys/kernel/random/uuid"], Code => 1);
      Expect (B, ["write", "/proc/fs/new"], Code => 1);
      Expect (B, ["print", "a"], Code => 0, Output => "a");
      Expect_Said (B, "stored");
      Expect (B, ["print", "a"], Code => 0, Output => "a");
      Expect_Said (B, "would have been skipped");
   end Test_Own_Proc;

   procedure Test_Writes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      B : constant Bench := New_Bench;
   begin
      Expect (B, ["write", "out/new"], Code => 0);
      Assert (Look (Top_Dir (B) & "/out/new").Kind = Missing, "discarded");
      Expect (B, ["write", "new"], Code => 1);
      Expect (B, ["write", "data/new"], Code => 1);
      Expect (B, ["write", "/tmp/new"], Code => 1);
      Expect (B, ["write", "/dev/shm/new"], Code => 1);
      Expect (B, ["write", "/new"], Code => 1);
   end Test_Writes;

   procedure Test_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      B : constant Bench := New_Bench;
   begin
      Ada.Directories.Create_Path (Top_Dir (B) & "/out");
      Put (Top_Dir (B) & "/out/old", "old", 8#644#);
      Expect (B, ["read", "out/old"], Code => 1);
      Assert (Look (Top_Dir (B) & "/out/old").Kind = Ordinary, "still there");
   end Test_Empty;

   procedure Test_Network (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      B : constant Bench := New_Bench;
   begin
      Expect_Plain (B, ["listen"], Code => 0);
      Expect (B, ["connect"], Code => 1);
   end Test_Network;

   procedure Test_Environment (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      B : constant Bench := New_Bench;
   begin
      Set_It ("PROBE_DECLARED", "yes");
      Set_It ("PROBE_OTHER", "no");
      Expect (B, ["env", "PROBE_DECLARED"], Code => 0, Output => "yes");
      Expect (B, ["env", "PROBE_OTHER"], Code => 1);
      Expect (B, ["env", "HOME"], Code => 1);
   end Test_Environment;

   procedure Test_No_Bwrap (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      B : Bench := New_Bench;
   begin
      B.Path := +"/none";
      Expect (B, ["print", "hello"], Code => 0, Output => "hello");
      Expect_Said (B, "sandbox");
      Expect (B, ["exit", "7"], Code => 7);
      Assert (not Has_Entries (B), "and nothing is stored");
   end Test_No_Bwrap;

   procedure Test_Off (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      B : Bench := New_Bench;
   begin
      B.Mode := +"off";
      Put (Top_Dir (B) & "/secret", "s", 8#644#);
      Expect (B, ["read", "secret"], Code => 0, Output => "s");
      Assert (not Has_Entries (B), "nothing");
   end Test_Off;

   procedure Test_Two_At_Once (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      B : constant Bench := New_Bench;
   begin
      Expect_Two (B, ["print", "hello"]);
      Expect (B, ["print", "hello"], Code => 0, Output => "hello");
      Expect_Said (B, "would have been skipped");
   end Test_Two_At_Once;

   procedure Test_Left_Overs (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      B : constant Bench := New_Bench;
   begin
      Expect (B, ["print", "hello"], Code => 0, Output => "hello");
      Cut_Entries (B);
      Expect (B, ["print", "hello"], Code => 0, Output => "hello");
      Expect_Said (B, "damaged");
   end Test_Left_Overs;

   procedure Test_Clean (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      B : constant Bench := New_Bench;
   begin
      Expect (B, ["write", "out/new"], Code => 0);
      Assert (Work_Is_Empty (B), "no folder of its own");
   end Test_Clean;

   procedure Test_Commands (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      B : constant Bench := New_Bench;
   begin
      Expect (B, ["print", "a"], Code => 0, Output => "a");
      Expect (B, ["print", "a"], Code => 0, Output => "a");
      Expect_Tool (B, ["stats"], Code => 0, Says => "would-be hits");
      Expect (B, ["print", "b"], Code => 0, Output => "b");
      Expect_Tool (B, ["why", "probe"], Code => 0, Says => "argument");
      Expect_Tool (B, ["clear"], Code => 0, Says => "cleared");
      Assert (not Has_Entries (B), "no entries");
      Expect_Tool (B, ["clear", "probe"], Code => 1, Says => "not stopped");
      Expect_Tool (B, ["fly"], Code => 2, Says => "fly");
      Expect_Tool (B, ["help"], Code => 0, Says => "--read");
   end Test_Commands;

   overriding
   procedure Register_Tests (T : in out Test) is
   begin
      Register_Routine
        (T,
         Test_Pass'Access,
         "a pass is stored, then seen as a hit, and runs both times");
      Register_Routine
        (T, Test_Exit'Access, "the command's exit code is the tool's");
      Register_Routine
        (T,
         Test_Reads'Access,
         "what is declared can be read; what is not cannot");
      Register_Routine
        (T,
         Test_Own_Proc'Access,
         "with --proc its own processes show, and nothing else of /proc");
      Register_Routine
        (T, Test_Writes'Access, "only a folder to write in can be written");
      Register_Routine
        (T, Test_Empty'Access, "a folder to write in is empty at the start");
      Register_Routine
        (T,
         Test_Network'Access,
         "no connection can be opened, not even to this machine");
      Register_Routine
        (T, Test_Environment'Access, "a variable is seen when it is declared");
      Register_Routine
        (T,
         Test_No_Bwrap'Access,
         "with no bwrap the command runs as without the tool");
      Register_Routine
        (T, Test_Off'Access, "off runs it plainly and stores nothing");
      Register_Routine
        (T,
         Test_Two_At_Once'Access,
         "two runs at once both pass, and leave one whole entry");
      Register_Routine
        (T, Test_Left_Overs'Access, "a half-written entry is no entry");
      Register_Routine
        (T, Test_Clean'Access, "nothing is left of a run but its entry");
      Register_Routine
        (T,
         Test_Commands'Access,
         "stats, why, clear, and a wrong command line");
   end Register_Tests;

   overriding
   function Name (T : Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("the tool, in real sandboxes");
   end Name;

end Adacache_Tool_Tests;
