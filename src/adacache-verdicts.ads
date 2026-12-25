--  The decision: run the command, or serve its stored pass.  The contracts
--  here are the plan's safety rules.

with Adacache.Settings;

package Adacache.Verdicts
  with Pure, SPARK_Mode
is

   use type Settings.Run_Mode;

   type Facts is record
      Mode          : Settings.Run_Mode;
      Settings_Read : Boolean;  --  every setting given could be read
      Sandboxed     : Boolean;  --  the sandbox works here
      Inputs_Read   : Boolean;  --  every input could be read and hashed
      Stopped       : Boolean;  --  a stored pass of this name once failed
      Found         : Boolean;  --  there is an entry under the key
      Intact        : Boolean;  --  it parses and its checksum matches
      Keys_Equal    : Boolean;  --  it is this key's
      Expired       : Boolean;
      Recheck_Due   : Boolean;  --  this hit is the one in N to run
   end record;

   --  What to do, and the first reason to run.
   type Verdict is
     (Run_Off,
      Run_Settings,
      Run_No_Sandbox,
      Run_Unread,
      Run_Stopped,
      Run_New,
      Run_Damaged,
      Run_Expired,
      Run_Watching,
      Run_Recheck,
      Serve);

   --  Whether the stored pass is one that On would serve or recheck.
   function Sound_Pass (F : Facts) return Boolean
   is (F.Settings_Read
       and then F.Sandboxed
       and then F.Inputs_Read
       and then not F.Stopped
       and then F.Found
       and then F.Intact
       and then F.Keys_Equal
       and then not F.Expired);

   function Judge (F : Facts) return Verdict
   with
     Post =>
       (Judge'Result = Serve)
       = (F.Mode = Settings.On
          and then Sound_Pass (F)
          and then not F.Recheck_Due)
       and then (Judge'Result in Run_Watching | Run_Recheck | Serve)
                = (F.Mode /= Settings.Off and then Sound_Pass (F));

   function Is_Hit (V : Verdict) return Boolean
   is (V in Run_Watching | Run_Recheck | Serve);

   --  A stored pass was sound, and the command, run anyway, failed.
   function Is_False_Hit (V : Verdict; Passed : Boolean) return Boolean
   is (V in Run_Watching | Run_Recheck and then not Passed);

   type Outcome is record
      Exit_Code   : Integer;
      Inputs_Same : Boolean;  --  hashed again after the run, all as before
      Output_Kept : Boolean;  --  all of it, within the size limit
   end record;

   function May_Store (V : Verdict; O : Outcome) return Boolean
   is (V in Run_New | Run_Damaged | Run_Expired | Run_Watching | Run_Recheck
       and then O.Exit_Code = 0
       and then O.Inputs_Same
       and then O.Output_Kept);

end Adacache.Verdicts;
