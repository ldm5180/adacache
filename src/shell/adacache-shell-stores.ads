--  The store: one folder, its owner's alone.
--
--    entries/KEY     a pass, as Adacache.Entries has it
--    stopped/NAME    a name whose stored pass proved false, and why
--    last/NAME       the inputs of the name's last run, previous/NAME those
--                    of the one before
--    work/PROCESS    what a run in progress writes
--    journal         a line for every run
--    compiles/KEY    a compile, as Adacache.Compile_Entries has it
--    lists/ASKED     the sources such a compile read, by name
--    compilers/...   a compiler's digest, and the files it was made of
--    reasons/UNIT    why the unit's last compile was no hit
--    compiled        a line for every compile

with Adacache.Ages;
with Adacache.Numbers;
with Adacache.Shell.Inputs;

package Adacache.Shell.Stores is

   type Store is private;

   --  Makes the store at Root, or opens it.  Not Ok when it is not a folder
   --  that is this user's, and closed to all others.
   procedure Open (S : out Store; Root : String; Ok : out Boolean);

   function Is_Open (S : Store) return Boolean;

   type Kept is record
      Key            : Digest_Text;
      Name           : Text;
      Started        : Ages.Moment;
      Took           : Numbers.Count;
      Output, Errors : Text;
   end record;

   --  Output or Errors over Entries.Max_Output is not kept.
   procedure Keep (S : Store; Pass : Kept; Ok : out Boolean);

   type Stored is record
      Found      : Boolean := False;
      Intact     : Boolean := False;
      Keys_Equal : Boolean := False;
      Started    : Ages.Moment := 0;
   end record;

   function Find (S : Store; Key : Digest_Text) return Stored;

   procedure Forget (S : Store; Key : Digest_Text);

   --  A folder of the store, or a file in it.
   function Place
     (S : Store; Folder : String; Name : String := "") return String;

   --  Every entry and compile; what is stopped stays stopped.
   procedure Clear_All (S : Store; Ok : out Boolean);

   --  Files of the folder go, longest unused first, until the rest take Limit
   --  bytes or fewer.
   procedure Trim
     (S : Store; Limit : Long_Long_Integer; Folder : String := "entries");

   procedure Stop (S : Store; Name, Reason : String; Ok : out Boolean);
   function Is_Stopped (S : Store; Name : String) return Boolean;
   function Stopped_Names (S : Store) return Word_List;

   --  Not Ok when Name was not stopped.
   procedure Lift (S : Store; Name : String; Ok : out Boolean);

   --  A line more in the journal, or in that of the compiles.
   procedure Note (S : Store; Line : String; Compiled : Boolean := False);
   function Journal_Path
     (S : Store; Compiled : Boolean := False) return String;

   --  The inputs of a name's run, and of its last two.
   procedure Keep_Inputs
     (S : Store; Name : String; Items : Inputs.Item_Lists.Vector);
   procedure Last_Inputs
     (S              : Store;
      Name           : String;
      Last, Previous : out Inputs.Item_Lists.Vector;
      Ok             : out Boolean);

   --  A new folder of this process's, "" when there can be none, and its
   --  end.
   function New_Work (S : Store) return String;
   procedure End_Work (S : Store);

   function Entry_Path (S : Store; Key : Digest_Text) return String;

private

   type Store is record
      Root : Text;  --  "" when not open
   end record;

end Adacache.Shell.Stores;
