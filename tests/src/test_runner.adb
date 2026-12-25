with Ada.Command_Line;
with AUnit;
use type AUnit.Status;
with AUnit.Reporter.Text;
with AUnit.Run;
with Adacache_Suite;
with Scratch;

procedure Test_Runner is
   function Run is new
     AUnit.Run.Test_Runner_With_Status (Adacache_Suite.Suite);
   Reporter : AUnit.Reporter.Text.Text_Reporter;
   Outcome  : AUnit.Status;
begin
   Scratch.Clear;
   Outcome := Run (Reporter);
   Ada.Command_Line.Set_Exit_Status
     (if Outcome = AUnit.Success
      then Ada.Command_Line.Success
      else Ada.Command_Line.Failure);
end Test_Runner;
