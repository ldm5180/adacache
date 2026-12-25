--  One run of a command, start to end.  Any doubt before it means it runs as
--  it would without this tool; any trouble after it changes nothing about its
--  result.

with Adacache.Ages;
with Adacache.Journal;
with Adacache.Numbers;
with Adacache.Shell.Inputs;
with Adacache.Shell.Stores;

package Adacache.Shell.Runs is

   --  The settings as they were given, "" for one that was not.
   type Setting_Words is record
      Mode                             : Text;
      Expire_Option, Expire_Variable   : Text;
      Recheck_Option, Recheck_Variable : Text;
   end record;

   --  How a command in the box ended.
   type Ran is record
      Code           : Integer := 0;
      Took           : Numbers.Count := 0;
      Output, Errors : Text;
      Output_Kept    : Boolean := False;  --  all of both is here
   end record;

   --  All that a run asks of the world and does to it.
   type World is interface;

   function Now (W : World) return Ages.Moment is abstract;
   function Zone (W : World; At_Moment : Ages.Moment) return Ages.Offset
   is abstract;
   function Milliseconds (W : World) return Numbers.Count is abstract;

   --  True one time in One_In, by chance.
   function Is_Drawn (W : World; One_In : Positive) return Boolean is abstract;

   function Sandbox_Works (W : World) return Boolean is abstract;
   function Is_Stopped (W : World; Name : String) return Boolean is abstract;
   function Find (W : World; Key : Digest_Text) return Stores.Stored
   is abstract;

   procedure Gather
     (W : in out World; R : Inputs.Request; G : out Inputs.Gathered)
   is abstract;
   procedure Run_Boxed (W : in out World; G : Inputs.Gathered; R : out Ran)
   is abstract;

   --  As without this tool.  The real one does not return.
   procedure Run_Plainly
     (W : in out World; R : Inputs.Request; Code : out Integer)
   is abstract;

   procedure Keep (W : in out World; Pass : Stores.Kept; Ok : out Boolean)
   is abstract;
   procedure Forget (W : in out World; Key : Digest_Text) is abstract;
   procedure Stop (W : in out World; Name, Reason : String) is abstract;
   procedure Note
     (W    : in out World;
      What : Journal.Event;
      Name : String;
      G    : Inputs.Gathered)
   is abstract;
   procedure Say (W : in out World; Line : String) is abstract;

   --  The command's exit code.
   function Run
     (W : in out World'Class; R : Inputs.Request; S : Setting_Words)
      return Integer;

end Adacache.Shell.Runs;
