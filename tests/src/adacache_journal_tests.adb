with AUnit.Assertions; use AUnit.Assertions;

with Adacache.Journal;  use Adacache.Journal;
with Adacache.Verdicts; use Adacache.Verdicts;

package body Adacache_Journal_Tests is

   use AUnit.Test_Cases.Registration;

   Pass : constant Event :=
     (At_Moment => 1_000,
      Judged    => Run_Watching,
      Code      => 0,
      False_Hit => False,
      Stored    => True,
      Took      => 500,
      Looked    => 20);

   procedure Test_Read_Back (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Line : constant String := Image (Pass, "tests");
      Back : constant Parsed := Parse (Line);
   begin
      Assert (Back.Ok, "it reads");
      Assert (Back.What = Pass, "the same event");
      Assert (Line (Back.First .. Back.Last) = "tests", "the same name");
      for V in Verdict loop
         Assert
           (Parse (Image ((Pass with delta Judged => V), "t")).What.Judged = V,
            V'Image & " reads back");
      end loop;
   end Test_Read_Back;

   procedure Test_Nonsense (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Line : constant String := Image (Pass, "tests");
   begin
      for Cut in 0 .. Line'Last - 1 loop
         Assert (not Parse (Line (1 .. Cut)).Ok, "cut to" & Cut'Image);
      end loop;
      Assert (not Parse (Line & "x").Ok, "more after it");
      Assert (not Parse ("2" & Line (2 .. Line'Last)).Ok, "another format");
      Assert (not Parse (Image (Pass, "tests") & Line).Ok, "two of them");
   end Test_Nonsense;

   procedure Test_Totals (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Sum : Totals;
   begin
      Add (Sum, (Pass with delta Judged => Run_New));
      Add (Sum, Pass);
      Add (Sum, (Pass with delta At_Moment => 2_000));
      Assert (Sum.Runs = 3, "three runs");
      Assert (Sum.Hits = 2 and then Sum.Hits_Since = 2, "two hits");
      Assert (Sum.First_Hit = 1_000 and then Sum.Last_Hit = 2_000, "when");
      Assert (Sum.Took = 1_500, "all the time they took");
      Assert (Sum.Saved = 2 * (500 - 20), "less what looking cost");
      Assert (Sum.Looked = 60, "looking cost that");
   end Test_Totals;

   procedure Test_False (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Sum : Totals;
   begin
      Add (Sum, Pass);
      Add (Sum, (Pass with delta False_Hit => True, Code => 1));
      Assert (Sum.Hits = 2 and then Sum.False_Hits = 1, "both counted");
      Assert (Sum.Hits_Since = 0, "and none since");
      Add (Sum, (Pass with delta At_Moment => 3_000));
      Assert (Sum.Hits_Since = 1 and then Sum.First_Hit = 3_000, "one since");
   end Test_False;

   procedure Test_Slower (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Sum : Totals;
   begin
      Add (Sum, (Pass with delta Took => 5, Looked => 20));
      Assert (Sum.Saved = 0, "nothing, never less");
   end Test_Slower;

   overriding
   procedure Register_Tests (T : in out Test) is
   begin
      Register_Routine
        (T, Test_Read_Back'Access, "a line reads back as the event it was");
      Register_Routine
        (T, Test_Nonsense'Access, "a line cut short or changed is refused");
      Register_Routine
        (T,
         Test_Totals'Access,
         "runs, hits and the time they would have saved");
      Register_Routine
        (T, Test_False'Access, "a false hit starts the count again");
      Register_Routine
        (T,
         Test_Slower'Access,
         "a hit that costs more to look up than to run saves nothing");
   end Register_Tests;

   overriding
   function Name (T : Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Adacache.Journal");
   end Name;

end Adacache_Journal_Tests;
