--  The real world, for Adacache.Shell.Runs.

with Adacache.Ages;
with Adacache.Journal;
with Adacache.Numbers;
with Adacache.Shell.Inputs;
with Adacache.Shell.Runs;
with Adacache.Shell.Stores;

package Adacache.Shell.Worlds is

   type Real is new Runs.World with private;

   --  With the store where this user's cache is, or with none.
   function Here return Real;

   function Store_Of (W : Real) return Stores.Store;

   overriding
   function Now (W : Real) return Ages.Moment;
   overriding
   function Zone (W : Real; At_Moment : Ages.Moment) return Ages.Offset;
   overriding
   function Milliseconds (W : Real) return Numbers.Count;
   overriding
   function Is_Drawn (W : Real; One_In : Positive) return Boolean;
   overriding
   function Sandbox_Works (W : Real) return Boolean;
   overriding
   function Is_Stopped (W : Real; Name : String) return Boolean;
   overriding
   function Find (W : Real; Key : Digest_Text) return Stores.Stored;
   overriding
   procedure Gather
     (W : in out Real; R : Inputs.Request; G : out Inputs.Gathered);
   overriding
   procedure Run_Boxed
     (W : in out Real; G : Inputs.Gathered; R : out Runs.Ran);
   overriding
   procedure Run_Plainly
     (W : in out Real; R : Inputs.Request; Code : out Integer);
   overriding
   procedure Keep (W : in out Real; Pass : Stores.Kept; Ok : out Boolean);
   overriding
   procedure Forget (W : in out Real; Key : Digest_Text);
   overriding
   procedure Stop (W : in out Real; Name, Reason : String);
   overriding
   procedure Note
     (W    : in out Real;
      What : Journal.Event;
      Name : String;
      G    : Inputs.Gathered);
   overriding
   procedure Say (W : in out Real; Line : String);

private

   type Real is new Runs.World with record
      Store : Stores.Store;
   end record;

end Adacache.Shell.Worlds;
