--  One compile of one Ada unit, start to end.  Any doubt before it means it
--  is compiled as it would be without this tool; any trouble after it changes
--  nothing about its result.

with Adacache.Settings;
with Adacache.Shell.Stores;
with Adacache.Verdicts;

package Adacache.Shell.Compiles is

   use type Verdicts.Verdict;

   type Request is record
      Root        : Text;       --  "" when there is none
      Working_Dir : Text;       --  where the object and the .ali go
      Command     : Word_List;  --  the compiler's path, and its words
   end record;

   type Ended is record
      Code      : Integer := 0;
      Judged    : Verdicts.Verdict := Verdicts.Run_Off;
      Stored    : Boolean := False;
      False_Hit : Boolean := False;
      Reason    : Text;  --  why it was left alone, or not stored
   end record;

   --  Nothing was compiled: the caller is to run the command as it is.
   function Is_Plain (O : Ended) return Boolean
   is (O.Judged
       in Verdicts.Run_Off
        | Verdicts.Run_Settings
        | Verdicts.Run_No_Sandbox
        | Verdicts.Run_Unread
        | Verdicts.Run_Stopped);

   --  What is stopped when a stored compile proves false.
   Stopped_Name : constant String := "compiles";

   --  Recheck: a hit, should this be one, is compiled anyway.  The current
   --  folder is the request's.
   procedure Run
     (S       : Stores.Store;
      Mode    : Settings.Run_Mode;
      Recheck : Boolean;
      R       : Request;
      O       : out Ended);

   --  Drops what was longest unused beyond what the compiles may take.  That
   --  has to look at them all, so it is done after one store in Trim_Rate.
   procedure Trim (S : Stores.Store);

   Trim_Rate : constant := 500;

end Adacache.Shell.Compiles;
