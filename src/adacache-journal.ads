--  One line for every run in the box, and what a run of lines adds up to.
--  This is what says whether serving hits would be safe, and worth it.

with Adacache.Ages;
with Adacache.Names;
with Adacache.Numbers;
with Adacache.Verdicts;

package Adacache.Journal
  with Pure, SPARK_Mode
is

   subtype Exit_Code is Natural range 0 .. 255;

   type Event is record
      At_Moment : Ages.Moment := 0;    --  the run's start
      Judged    : Verdicts.Verdict := Verdicts.Run_Off;
      Code      : Exit_Code := 0;
      False_Hit : Boolean := False;    --  a sound stored pass, and it failed
      Stored    : Boolean := False;
      Took      : Numbers.Count := 0;  --  the command, in milliseconds
      Looked    : Numbers.Count := 0;  --  looking it up, in milliseconds
   end record;

   Max_Line : constant := 400;

   --  A line, less its end.
   function Image (What : Event; Name : String) return String
   with
     Pre  => Names.Is_Name (Name),
     Post => Image'Result'First = 1 and then Image'Result'Length <= Max_Line;

   --  The event a line tells of, and its name, Line (First .. Last).
   type Parsed is record
      Ok    : Boolean := False;
      What  : Event;
      First : Positive := 1;
      Last  : Natural := 0;
   end record;

   function Parse (Line : String) return Parsed
   with
     Pre  => Line'First = 1 and then Line'Last in 0 .. 2**16,
     Post =>
       (if Parse'Result.Ok
        then
          Parse'Result.First >= 1
          and then Parse'Result.Last <= Line'Last
          and then Names.Is_Name
                     (Line (Parse'Result.First .. Parse'Result.Last)));

   type Totals is record
      Runs, Hits, False_Hits : Numbers.Count := 0;
      Hits_Since             : Numbers.Count := 0;  --  the last false one
      First_Hit, Last_Hit    : Ages.Moment := 0;    --  of those since
      Took, Saved, Looked    : Numbers.Count := 0;
   end record;

   --  A hit saves what the command took, less what looking it up cost.
   procedure Add (T : in out Totals; What : Event)
   with
     Post =>
       T.Hits >= T'Old.Hits and then (if What.False_Hit then T.Hits_Since = 0);

end Adacache.Journal;
