package body Adacache.Verdicts
  with SPARK_Mode
is

   function Judge (F : Facts) return Verdict
   is (if F.Mode = Settings.Off
       then Run_Off
       elsif not F.Settings_Read
       then Run_Settings
       elsif not F.Sandboxed
       then Run_No_Sandbox
       elsif not F.Inputs_Read
       then Run_Unread
       elsif F.Stopped
       then Run_Stopped
       elsif not F.Found
       then Run_New
       elsif not F.Intact or else not F.Keys_Equal
       then Run_Damaged
       elsif F.Expired
       then Run_Expired
       elsif F.Mode = Settings.Watch
       then Run_Watching
       elsif F.Recheck_Due
       then Run_Recheck
       else Serve);

end Adacache.Verdicts;
