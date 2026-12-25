--  A world with no clock, no files and no processes: what each question is
--  answered is set beforehand, and what is done is counted.

with Adacache.Ages;
with Adacache.Journal;
with Adacache.Numbers;
with Adacache.Shell; use Adacache.Shell;
with Adacache.Shell.Inputs;
with Adacache.Shell.Runs;
with Adacache.Shell.Stores;

package Fake_Worlds is

   package Runs renames Adacache.Shell.Runs;

   --  2025-12-24 12:00 UTC.
   Noon : constant Adacache.Ages.Moment := 1_766_577_600;

   --  How long two things take there, in milliseconds.
   Gathering : constant := 10;
   Running   : constant := 100;

   type Fake is new Runs.World with record
      Time        : Adacache.Ages.Moment := Noon;
      Box_Works   : Boolean := True;
      Problem     : Text;
      Edited      : Boolean := False;
      Stopped     : Boolean := False;
      Found       : Boolean := False;
      Intact      : Boolean := True;
      Entry_Start : Adacache.Ages.Moment := Noon - 60;
      Code        : Integer := 0;
      Box_Starts  : Boolean := True;
      Output_Kept : Boolean := True;
      Elapsed     : Adacache.Numbers.Count := 0;  --  milliseconds

      Gathers, Boxed, Plainly, Kept, Stops, Forgets : Natural := 0;
      Kept_Start                                    : Adacache.Ages.Moment :=
        0;
      Last                                          : Adacache.Journal.Event;
      Said                                          : Text;
   end record;

   --  One with a sound pass a minute old.
   function Hit return Fake
   is (Runs.World with Found => True, others => <>);

   function Asked return Adacache.Shell.Inputs.Request
   is (Name => +"tests", Command => ["t"], others => <>);

   Plain : constant Runs.Setting_Words := (others => <>);

   overriding
   function Now (W : Fake) return Adacache.Ages.Moment
   is (W.Time);

   overriding
   function Zone
     (W : Fake; At_Moment : Adacache.Ages.Moment) return Adacache.Ages.Offset
   is (0);

   overriding
   function Milliseconds (W : Fake) return Adacache.Numbers.Count
   is (W.Elapsed);

   overriding
   function Is_Drawn (W : Fake; One_In : Positive) return Boolean
   is (False);

   overriding
   function Sandbox_Works (W : Fake) return Boolean
   is (W.Box_Works);

   overriding
   function Is_Stopped (W : Fake; Name : String) return Boolean
   is (W.Stopped);

   overriding
   function Find
     (W : Fake; Key : Digest_Text) return Adacache.Shell.Stores.Stored
   is (Found      => W.Found,
       Intact     => W.Intact,
       Keys_Equal => True,
       Started    => W.Entry_Start);

   overriding
   procedure Gather
     (W : in out Fake;
      R : Adacache.Shell.Inputs.Request;
      G : out Adacache.Shell.Inputs.Gathered);

   overriding
   procedure Run_Boxed
     (W : in out Fake; G : Adacache.Shell.Inputs.Gathered; R : out Runs.Ran);

   overriding
   procedure Run_Plainly
     (W : in out Fake; R : Adacache.Shell.Inputs.Request; Code : out Integer);

   overriding
   procedure Keep
     (W : in out Fake; Pass : Adacache.Shell.Stores.Kept; Ok : out Boolean);

   overriding
   procedure Forget (W : in out Fake; Key : Digest_Text);

   overriding
   procedure Stop (W : in out Fake; Name, Reason : String);

   overriding
   procedure Note
     (W    : in out Fake;
      What : Adacache.Journal.Event;
      Name : String;
      G    : Adacache.Shell.Inputs.Gathered);

   overriding
   procedure Say (W : in out Fake; Line : String);

end Fake_Worlds;
