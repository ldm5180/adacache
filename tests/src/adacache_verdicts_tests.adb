with AUnit.Assertions; use AUnit.Assertions;

with Adacache.Settings; use Adacache.Settings;
with Adacache.Verdicts; use Adacache.Verdicts;

package body Adacache_Verdicts_Tests is

   use AUnit.Test_Cases.Registration;

   Sound : constant Facts :=
     (Mode          => On,
      Settings_Read => True,
      Sandboxed     => True,
      Inputs_Read   => True,
      Stopped       => False,
      Found         => True,
      Intact        => True,
      Keys_Equal    => True,
      Expired       => False,
      Recheck_Due   => False);

   procedure Test_Serve (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Judge (Sound) = Serve, "every fact is good");
   end Test_Serve;

   procedure Test_Each_Fact (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert (Judge ((Sound with delta Mode => Off)) = Run_Off, "off");
      Assert
        (Judge ((Sound with delta Settings_Read => False)) = Run_Settings,
         "a setting that cannot be read");
      Assert
        (Judge ((Sound with delta Sandboxed => False)) = Run_No_Sandbox,
         "no sandbox");
      Assert
        (Judge ((Sound with delta Inputs_Read => False)) = Run_Unread,
         "an input that cannot be read");
      Assert
        (Judge ((Sound with delta Stopped => True)) = Run_Stopped,
         "a stopped command");
      Assert (Judge ((Sound with delta Found => False)) = Run_New, "no entry");
      Assert
        (Judge ((Sound with delta Intact => False)) = Run_Damaged,
         "a damaged entry");
      Assert
        (Judge ((Sound with delta Keys_Equal => False)) = Run_Damaged,
         "another key's entry");
      Assert
        (Judge ((Sound with delta Expired => True)) = Run_Expired,
         "an old pass");
      Assert
        (Judge ((Sound with delta Mode => Watch)) = Run_Watching, "watching");
      Assert
        (Judge ((Sound with delta Recheck_Due => True)) = Run_Recheck,
         "a recheck");
   end Test_Each_Fact;

   procedure Test_Watch_First (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert
        (Judge ((Sound with delta Mode => Watch, Recheck_Due => True))
         = Run_Watching,
         "it would have been a hit");
   end Test_Watch_First;

   procedure Test_Hits (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      for V in Verdict loop
         Assert
           (Is_Hit (V) = (V in Run_Watching | Run_Recheck | Serve),
            V'Image & " as a hit");
         Assert
           (Is_False_Hit (V, Passed => False)
            = (V in Run_Watching | Run_Recheck),
            V'Image & " that then failed");
         Assert
           (not Is_False_Hit (V, Passed => True), V'Image & " that passed");
      end loop;
   end Test_Hits;

   procedure Test_May_Store (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Good : constant Outcome :=
        (Exit_Code => 0, Inputs_Same => True, Output_Kept => True);
   begin
      for V in Verdict loop
         Assert
           (May_Store (V, Good)
            = (V
               in Run_New
                | Run_Damaged
                | Run_Expired
                | Run_Watching
                | Run_Recheck),
            V'Image & " and a pass");
         Assert
           (not May_Store (V, (Good with delta Exit_Code => 1)), "a failure");
         Assert
           (not May_Store (V, (Good with delta Inputs_Same => False)),
            "an input that changed");
         Assert
           (not May_Store (V, (Good with delta Output_Kept => False)),
            "an output that was not kept");
      end loop;
   end Test_May_Store;

   overriding
   procedure Register_Tests (T : in out Test) is
   begin
      Register_Routine (T, Test_Serve'Access, "a sound pass is served");
      Register_Routine
        (T,
         Test_Each_Fact'Access,
         "each bad fact alone means run, and is the reason");
      Register_Routine
        (T,
         Test_Watch_First'Access,
         "in watch mode a recheck due is still a watched hit");
      Register_Routine
        (T, Test_Hits'Access, "what counts as a hit, and as a false one");
      Register_Routine
        (T, Test_May_Store'Access, "only a clean pass is stored");
   end Register_Tests;

   overriding
   function Name (T : Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Adacache.Verdicts");
   end Name;

end Adacache_Verdicts_Tests;
