with AUnit.Assertions; use AUnit.Assertions;

with Adacache.Shell;      use Adacache.Shell;
with Adacache.Shell.Runs; use Adacache.Shell.Runs;
with Adacache.Verdicts;   use Adacache.Verdicts;
with Fake_Worlds;         use Fake_Worlds;
with Scratch;             use Scratch;

package body Adacache_Shell_Runs_Tests is

   use AUnit.Test_Cases.Registration;

   procedure Test_New (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      W : Fake;
   begin
      Assert (Run (W, Asked, Plain) = 0, "it passes");
      Assert (W.Boxed = 1 and then W.Plainly = 0, "one run, in the box");
      Assert (W.Kept = 1, "kept");
      Assert (W.Last.Judged = Run_New and then W.Last.Stored, "noted");
      Assert (W.Kept_Start = Noon, "from when it began, not ended");
   end Test_New;

   procedure Test_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      W : Fake;
   begin
      W.Code := 3;
      Assert (Run (W, Asked, Plain) = 3, "3");
      Assert (W.Kept = 0, "not kept");
      Assert (W.Last.Code = 3 and then not W.Last.Stored, "noted");
   end Test_Failure;

   procedure Test_Watch_Hit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      W : Fake := Hit;
   begin
      Assert (Run (W, Asked, Plain) = 0, "it passes");
      Assert (W.Boxed = 1, "it ran");
      Assert (W.Last.Judged = Run_Watching, "it was a hit");
      Assert (W.Kept = 1, "the newer pass takes its place");
      Assert (Has (To_String (W.Said), "would have been skipped"), "said");
      Assert (W.Last.Took = Running, "what serving it would have saved");
      Assert
        (W.Last.Looked = Gathering, "less looking up, not the checks after");
   end Test_Watch_Hit;

   procedure Test_False_Hit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      W : Fake := Hit;
   begin
      W.Code := 1;
      Assert (Run (W, Asked, Plain) = 1, "it fails");
      Assert (W.Stops = 1 and then W.Forgets = 1, "stopped and forgotten");
      Assert (W.Last.False_Hit, "noted");
      Assert (Has (To_String (W.Said), "FALSE HIT"), "loudly");
   end Test_False_Hit;

   procedure Test_Edited (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      W : Fake := Hit;
   begin
      W.Edited := True;
      Assert (Run (W, Asked, Plain) = 0, "it passes");
      Assert (W.Kept = 0, "but is not kept");
      W := Hit;
      W.Edited := True;
      W.Code := 1;
      Assert (Run (W, Asked, Plain) = 1, "it fails");
      Assert (W.Stops = 0, "the pass was not of these inputs");
   end Test_Edited;

   procedure Test_Plainly (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      W : Fake := Hit;
   begin
      Assert (Run (W, Asked, (Plain with delta Mode => +"off")) = 0, "off");
      Assert (W.Plainly = 1 and then W.Boxed = 0, "plainly");
      Assert (W.Gathers = 0, "with nothing looked at");
      W := Hit;
      Assert (Run (W, Asked, (Plain with delta Mode => +"fast")) = 0, "bad");
      Assert (W.Plainly = 1 and then W.Kept = 0, "plainly");
      Assert (Has (To_String (W.Said), "ADACACHE"), "and says which");
      W := Hit;
      Assert
        (Run (W, Asked, (Plain with delta Expire_Option => +"never")) = 0,
         "a bad expiry");
      Assert (W.Plainly = 1 and then W.Kept = 0, "plainly");
      W := Hit;
      W.Box_Works := False;
      Assert (Run (W, Asked, Plain) = 0, "no box");
      Assert (W.Plainly = 1 and then W.Kept = 0, "plainly");
      Assert (Has (To_String (W.Said), "sandbox"), "and says so");
      W := Hit;
      W.Problem := +"x cannot be read";
      Assert (Run (W, Asked, Plain) = 0, "a bad input");
      Assert (W.Plainly = 1 and then W.Kept = 0, "plainly");
      Assert (Has (To_String (W.Said), "x cannot be read"), "and says which");
   end Test_Plainly;

   procedure Test_Not_Started (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      W : Fake := Hit;
   begin
      W.Box_Starts := False;
      Assert (Run (W, Asked, Plain) = 0, "it passes");
      Assert (W.Plainly = 1 and then W.Kept = 0, "plainly");
      Assert (W.Stops = 0 and then W.Forgets = 0, "no pass proved false");
      Assert (Has (To_String (W.Said), "did not start"), "and says so");
   end Test_Not_Started;

   procedure Test_Old (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      W : Fake := Hit;
   begin
      W.Time := W.Entry_Start + 24 * 3_600;
      Assert (Run (W, Asked, Plain) = 0, "a day later");
      Assert (W.Last.Judged = Run_Expired and then W.Kept = 1, "expired");
      W := Hit;
      Assert
        (Run (W, Asked, (Plain with delta Expire_Variable => +"30s")) = 0,
         "a stricter expiry than when it was kept");
      Assert (W.Last.Judged = Run_Expired, "applies to it");
      W := Hit;
      W.Intact := False;
      Assert (Run (W, Asked, Plain) = 0, "damaged");
      Assert (W.Last.Judged = Run_Damaged and then W.Kept = 1, "kept anew");
   end Test_Old;

   procedure Test_Stopped (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      W : Fake := Hit;
   begin
      W.Stopped := True;
      Assert (Run (W, Asked, Plain) = 0, "it passes");
      Assert (W.Boxed = 1 and then W.Kept = 0, "in the box, not kept");
      Assert (Has (To_String (W.Said), "adacache clear tests"), "how to lift");
   end Test_Stopped;

   procedure Test_On_Waits (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      W : Fake := Hit;
   begin
      Assert (Run (W, Asked, (Plain with delta Mode => +"on")) = 0, "on");
      Assert (W.Boxed = 1, "it ran");
      Assert (Has (To_String (W.Said), "watching"), "and says why");
   end Test_On_Waits;

   procedure Test_Output_Lost (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      W : Fake;
   begin
      W.Output_Kept := False;
      Assert (Run (W, Asked, Plain) = 0, "it passes");
      Assert (W.Kept = 0, "not kept");
   end Test_Output_Lost;

   overriding
   procedure Register_Tests (T : in out Test) is
   begin
      Register_Routine
        (T,
         Test_New'Access,
         "a first pass runs once, in the box, and is kept");
      Register_Routine
        (T,
         Test_Failure'Access,
         "a failure is never kept, and its code comes back");
      Register_Routine
        (T,
         Test_Watch_Hit'Access,
         "in watch mode a hit still runs, and is kept afresh");
      Register_Routine
        (T,
         Test_False_Hit'Access,
         "a hit that then fails stops the name, and says so");
      Register_Routine
        (T,
         Test_Edited'Access,
         "an input edited during the run: neither kept nor a false hit");
      Register_Routine
        (T,
         Test_Plainly'Access,
         "off, a bad setting, no box or a bad input: as without it");
      Register_Routine
        (T,
         Test_Not_Started'Access,
         "a box that does not start: as without it, and no false hit");
      Register_Routine
        (T,
         Test_Old'Access,
         "an expired or damaged pass is no hit, and a new one is kept");
      Register_Routine
        (T, Test_Stopped'Access, "a stopped name runs and keeps nothing");
      Register_Routine
        (T,
         Test_On_Waits'Access,
         "on is not served yet: it watches, and says so");
      Register_Routine
        (T,
         Test_Output_Lost'Access,
         "an output too long to keep keeps no pass");
   end Register_Tests;

   overriding
   function Name (T : Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Adacache.Shell.Runs");
   end Name;

end Adacache_Shell_Runs_Tests;
