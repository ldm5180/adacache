with Ada.Exceptions;

with Adacache.Settings;
with Adacache.Shell.Clocks;
with Adacache.Shell.Processes;
with Adacache.Verdicts;

package body Adacache.Shell.Runs is

   use type Settings.Run_Mode;

   --  Serving is the plan's stage 4, and waits for what watching shows.
   Serving_Is_Open : constant Boolean := False;

   --  As much of a key as tells it from others at a glance.
   Shown_Key : constant := 12;

   --  All that is known before the command runs.
   type Finding is record
      Facts   : Verdicts.Facts := (Mode => Settings.Off, others => False);
      Trouble : Text;  --  why it would run plainly
      Inputs  : Shell.Inputs.Gathered;
      Stored  : Stores.Stored;
   end record;

   -------------------
   -- Read_Settings --
   -------------------

   procedure Read_Settings
     (W       : in out World'Class;
      S       : Setting_Words;
      F       : in out Finding;
      Options : out Settings.Choice)
   is
      Mode_Ok : Boolean;
   begin
      Settings.Read_Mode (To_String (S.Mode), F.Facts.Mode, Mode_Ok);
      Options :=
        Settings.Choose
          (To_String (S.Expire_Option),
           To_String (S.Expire_Variable),
           To_String (S.Recheck_Option),
           To_String (S.Recheck_Variable));
      if not Mode_Ok then
         F.Trouble :=
           +("ADACACHE is '"
             & To_String (S.Mode)
             & "', which is not off, watch or on");
      elsif not Options.Ok and then F.Facts.Mode /= Settings.Off then
         F.Trouble := +"the expiry or the recheck given cannot be read";
      elsif F.Facts.Mode = Settings.On and then not Serving_Is_Open then
         W.Say ("on is not open yet (PLAN.md, stage 4): watching");
         F.Facts.Mode := Settings.Watch;
      end if;
      F.Facts.Settings_Read := Mode_Ok and then Options.Ok;
   end Read_Settings;

   -------------
   -- Look_Up --
   -------------

   --  The stored pass, and what there is to say against it.
   procedure Look_Up
     (W       : World'Class;
      R       : Inputs.Request;
      Options : Settings.Choice;
      F       : in out Finding)
   is
      Now : constant Ages.Moment := W.Now;
   begin
      F.Facts.Stopped := W.Is_Stopped (To_String (R.Name));
      F.Stored := W.Find (F.Inputs.Key);
      F.Facts.Found := F.Stored.Found;
      F.Facts.Intact := F.Stored.Intact;
      F.Facts.Keys_Equal := F.Stored.Keys_Equal;
      F.Facts.Expired :=
        Ages.Expired
          (Options.Expires,
           F.Stored.Started,
           Now,
           W.Zone (F.Stored.Started),
           W.Zone (Now));
      F.Facts.Recheck_Due := W.Is_Drawn (Options.Recheck);
   end Look_Up;

   ----------------
   -- Find_Facts --
   ----------------

   --  Stops at the first thing that means the command runs plainly.
   procedure Find_Facts
     (W : in out World'Class;
      R : Inputs.Request;
      S : Setting_Words;
      F : in out Finding)
   is
      Options : Settings.Choice;
   begin
      Read_Settings (W, S, F, Options);
      if F.Facts.Mode = Settings.Off or else not F.Facts.Settings_Read then
         return;
      end if;
      F.Facts.Sandboxed := W.Sandbox_Works;
      if not F.Facts.Sandboxed then
         F.Trouble := +"no sandbox can be made here (is bwrap installed?)";
         return;
      end if;
      W.Gather (R, F.Inputs);
      F.Facts.Inputs_Read := F.Inputs.Ok;
      F.Trouble := F.Inputs.Problem;
      if F.Facts.Inputs_Read then
         Look_Up (W, R, Options, F);
      end if;
   exception
      when E : others =>
         F.Facts.Inputs_Read := False;
         F.Trouble := +("unexpected: " & Ada.Exceptions.Exception_Message (E));
   end Find_Facts;

   -----------
   -- Shown --
   -----------

   function Shown (W : World'Class; F : Finding) return String
   is ("the pass of "
       & Clocks.Image (F.Stored.Started, W.Zone (F.Stored.Started))
       & ", key "
       & F.Inputs.Key (1 .. Shown_Key));

   function Reason (V : Verdicts.Verdict) return String
   is (case V is
         when Verdicts.Run_New     => "its inputs are new",
         when Verdicts.Run_Damaged => "its entry is damaged",
         when Verdicts.Run_Expired => "its pass has expired",
         when Verdicts.Run_Stopped => "it is stopped",
         when others               => "it runs");

   --  Why a run is not stored.
   function Not_Kept (O : Verdicts.Outcome) return String
   is (if O.Exit_Code /= 0
       then "it failed"
       elsif not O.Inputs_Same
       then "an input changed while it ran"
       elsif not O.Output_Kept
       then "its output is too long to keep"
       else "the store cannot be written");

   ------------
   -- Report --
   ------------

   procedure Report
     (W    : in out World'Class;
      Name : String;
      F    : Finding;
      V    : Verdicts.Verdict;
      O    : Verdicts.Outcome;
      E    : Journal.Event)
   is
      use type Verdicts.Verdict;
      Kept : constant String :=
        (if E.Stored then "stored" else "not stored: " & Not_Kept (O));
   begin
      if E.False_Hit then
         W.Say
           (Name
            & ": FALSE HIT: "
            & Shown (W, F)
            & " would have been served, and the command fails.  Find out what"
            & " it depends on that is not declared; then: adacache clear "
            & Name);
      elsif V = Verdicts.Run_Stopped then
         W.Say
           (Name
            & ": stopped since a stored pass proved false; to go on:"
            & " adacache clear "
            & Name);
      elsif Verdicts.Is_Hit (V) then
         W.Say
           (Name
            & ": would have been skipped, by "
            & Shown (W, F)
            & "; it ran, "
            & Kept);
      else
         W.Say (Name & ": " & Reason (V) & "; " & Kept);
      end if;
   end Report;

   ------------
   -- Settle --
   ------------

   --  After the command: keep its pass or not, and tell.
   procedure Settle
     (W       : in out World'Class;
      R       : Inputs.Request;
      F       : Finding;
      V       : Verdicts.Verdict;
      Started : Ages.Moment;
      Done    : Ran;
      Looked  : Numbers.Count)
   is
      Name  : constant String := To_String (R.Name);
      After : Inputs.Gathered;
      O     : Verdicts.Outcome;
      E     : Journal.Event;
   begin
      W.Gather (R, After);
      O :=
        (Exit_Code   => Done.Code,
         Inputs_Same => Inputs.Unchanged (F.Inputs, After),
         Output_Kept => Done.Output_Kept);
      E.False_Hit :=
        O.Inputs_Same
        and then Verdicts.Is_False_Hit (V, Passed => Done.Code = 0);
      if E.False_Hit then
         W.Stop (Name, Shown (W, F) & " proved false");
         W.Forget (F.Inputs.Key);
      elsif Verdicts.May_Store (V, O) then
         W.Keep
           ((Key     => F.Inputs.Key,
             Name    => R.Name,
             Started => Started,
             Took    => Done.Took,
             Output  => Done.Output,
             Errors  => Done.Errors),
            E.Stored);
      end if;
      E.At_Moment := Started;
      E.Judged := V;
      E.Code := Integer'Max (0, Integer'Min (Done.Code, 255));
      E.Took := Done.Took;
      E.Looked := Looked;
      W.Note (E, Name, F.Inputs);
      Report (W, Name, F, V, O, E);
   exception
      when Problem : others =>
         W.Say
           (Name
            & ": not stored: "
            & Ada.Exceptions.Exception_Message (Problem));
   end Settle;

   ---------
   -- Run --
   ---------

   function Run
     (W : in out World'Class; R : Inputs.Request; S : Setting_Words)
      return Integer
   is
      Before  : constant Numbers.Count := W.Milliseconds;
      F       : Finding;
      V       : Verdicts.Verdict;
      Started : Ages.Moment;
      Looked  : Numbers.Count;
      Done    : Ran;
      Code    : Integer;
   begin
      Find_Facts (W, R, S, F);
      V := Verdicts.Judge (F.Facts);
      if V in Verdicts.Run_Off .. Verdicts.Run_Unread then
         if F.Trouble /= "" then
            W.Say
              (To_String (R.Name)
               & ": runs without the cache: "
               & To_String (F.Trouble));
         end if;
         W.Run_Plainly (R, Code);
         return Code;
      end if;
      Looked := Numbers.Count'Max (0, W.Milliseconds - Before);
      Started := W.Now;
      W.Run_Boxed (F.Inputs, Done);
      if Done.Code = Processes.Not_Started then
         W.Say
           (To_String (R.Name)
            & ": runs without the cache: the sandbox did not start");
         W.Run_Plainly (R, Code);
         return Code;
      end if;
      Settle (W, R, F, V, Started, Done, Looked);
      return Done.Code;
   end Run;

end Adacache.Shell.Runs;
