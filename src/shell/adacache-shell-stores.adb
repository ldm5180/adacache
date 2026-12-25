with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;
with GNAT.OS_Lib;
with GNAT.SHA256;

with Adacache.Entries;
with Adacache.Records;
with Adacache.Shell.Files;
with Adacache.Shell.Posix;

package body Adacache.Shell.Stores is

   use type Files.File_Kind;
   use type Files.Text_Access;
   use type Records.Kind;

   package OS renames GNAT.OS_Lib;

   Private_Folder : constant := 8#700#;

   --  More than the inputs of any run fill, as text.
   Max_Inputs : constant := 2**28;

   function Folders return Word_List
   is (["entries",
        "stopped",
        "last",
        "previous",
        "work",
        "compiles",
        "lists",
        "compilers",
        "reasons"]);

   function Under (S : Store; Path : String) return String
   is (To_String (S.Root) & "/" & Path);

   function Is_Open (S : Store) return Boolean
   is (S.Root /= +"");

   function Entry_Path (S : Store; Key : Digest_Text) return String
   is (Under (S, "entries/" & Key));

   function Journal_Path (S : Store; Compiled : Boolean := False) return String
   is (Under (S, (if Compiled then "compiled" else "journal")));

   function Place
     (S : Store; Folder : String; Name : String := "") return String
   is (Under (S, Folder & (if Name = "" then "" else "/" & Name)));

   ------------------
   -- Is_Mine_Alone --
   ------------------

   function Is_Mine_Alone (Path : String) return Boolean is
      Found : constant Files.Status := Files.Look (Path);
   begin
      return
        Found.Kind = Files.Folder
        and then Found.Mode = Private_Folder
        and then Found.Owner = Posix.Own_User;
   end Is_Mine_Alone;

   ----------------
   -- Drop_Stale --
   ----------------

   --  What a run that was killed left behind: its process is gone.
   procedure Drop_Stale (S : Store) is
      Names  : Word_List;
      Unused : Boolean;
   begin
      Files.Names_In (Under (S, "work"), Names, Unused);
      for Name of Names loop
         if Files.Look ("/proc/" & Name).Kind = Files.Missing then
            Files.Remove_Tree (Under (S, "work/" & Name), Unused);
         end if;
      end loop;
   end Drop_Stale;

   ----------
   -- Open --
   ----------

   procedure Open (S : out Store; Root : String; Ok : out Boolean) is
   begin
      S := (Root => +"");
      Ok := False;
      if Root = "" then
         return;
      end if;
      Files.Make_Private (Root, Ok);
      Ok := Ok and then Is_Mine_Alone (Root);
      for Name of Folders loop
         if Ok then
            Files.Make_Private (Root & "/" & Name, Ok);
         end if;
      end loop;
      if Ok then
         S := (Root => +Root);
         Drop_Stale (S);
      end if;
   end Open;

   ----------
   -- Keep --
   ----------

   procedure Keep (S : Store; Pass : Kept; Ok : out Boolean) is
      package Unbounded renames Ada.Strings.Unbounded;
   begin
      Ok :=
        Is_Open (S)
        and then Unbounded.Length (Pass.Output) <= Entries.Max_Output
        and then Unbounded.Length (Pass.Errors) <= Entries.Max_Output;
      if not Ok then
         return;
      end if;
      declare
         Head : constant String :=
           Entries.Head
             (To_String (Pass.Name),
              Pass.Key,
              Pass.Started,
              Pass.Took,
              To_String (Pass.Output),
              To_String (Pass.Errors));
      begin
         Files.Replace
           (Entry_Path (S, Pass.Key),
            Head & Records.Image (Records.Checksum, GNAT.SHA256.Digest (Head)),
            Ok);
      end;
   end Keep;

   -----------
   -- Judged --
   -----------

   --  What the text of an entry's file is worth, for Key.
   function Judged (Text : String; Key : Digest_Text) return Stored is
      E : constant Entries.Layout := Entries.Parse (Text);
   begin
      if not E.Ok
        or else GNAT.SHA256.Digest (Text (Text'First .. E.Covered))
                /= Text (E.Check.First .. E.Check.Last)
      then
         return (Found => True, others => <>);
      end if;
      return
        (Found      => True,
         Intact     => True,
         Keys_Equal => Text (E.Key.First .. E.Key.Last) = Key,
         Started    => E.Started);
   end Judged;

   ----------
   -- Find --
   ----------

   function Find (S : Store; Key : Digest_Text) return Stored is
      Whole : Files.Text_Access;
      Ok    : Boolean;
   begin
      if not Is_Open (S)
        or else Files.Look (Entry_Path (S, Key)).Kind = Files.Missing
      then
         return (others => <>);
      end if;
      Files.Read_Whole (Entry_Path (S, Key), Entries.Max_Text, Whole, Ok);
      if not Ok then
         return (Found => True, others => <>);
      end if;
      return Result : constant Stored := Judged (Whole.all, Key) do
         Files.Free (Whole);
      end return;
   end Find;

   ------------
   -- Forget --
   ------------

   procedure Forget (S : Store; Key : Digest_Text) is
      Unused : Boolean;
   begin
      if Is_Open (S) then
         Unused := Posix.Unlink (Entry_Path (S, Key));
      end if;
   end Forget;

   ---------------
   -- Clear_All --
   ---------------

   procedure Clear_All (S : Store; Ok : out Boolean) is
      Names : Word_List;
      Read  : Boolean;
   begin
      Ok := True;
      for Folder of
        Word_List'["entries", "compiles", "lists", "compilers", "reasons"]
      loop
         Files.Names_In (Place (S, Folder), Names, Read);
         Ok := Ok and then Read;
         for Name of Names loop
            Ok := Posix.Unlink (Place (S, Folder, Name)) and then Ok;
         end loop;
      end loop;
   end Clear_All;

   ----------
   -- Trim --
   ----------

   type Sized is record
      Name           : Text;
      Size, Modified : Long_Long_Integer;
   end record;

   package Sized_Lists is new Ada.Containers.Vectors (Positive, Sized);

   function Older (A, B : Sized) return Boolean
   is (A.Modified < B.Modified);

   package By_Age is new Sized_Lists.Generic_Sorting (Older);

   procedure Trim
     (S : Store; Limit : Long_Long_Integer; Folder : String := "entries")
   is
      Names  : Word_List;
      All_Of : Sized_Lists.Vector;
      Total  : Long_Long_Integer := 0;
      Unused : Boolean;
   begin
      Files.Names_In (Place (S, Folder), Names, Unused);
      for Name of Names loop
         declare
            Found : constant Files.Status :=
              Files.Look (Place (S, Folder, Name));
         begin
            All_Of.Append (Sized'(+Name, Found.Size, Found.Modified));
            Total := Total + Found.Size;
         end;
      end loop;
      By_Age.Sort (All_Of);
      for One of All_Of loop
         exit when Total <= Limit;
         Unused := Posix.Unlink (Place (S, Folder, To_String (One.Name)));
         Total := Total - One.Size;
      end loop;
   end Trim;

   ----------
   -- Stop --
   ----------

   procedure Stop (S : Store; Name, Reason : String; Ok : out Boolean) is
   begin
      Ok := Is_Open (S);
      if Ok then
         Files.Replace (Under (S, "stopped/" & Name), Reason, Ok);
      end if;
   end Stop;

   function Is_Stopped (S : Store; Name : String) return Boolean
   is (Is_Open (S)
       and then Files.Look (Under (S, "stopped/" & Name)).Kind
                /= Files.Missing);

   function Stopped_Names (S : Store) return Word_List is
      Names  : Word_List;
      Unused : Boolean;
   begin
      Files.Names_In (Under (S, "stopped"), Names, Unused);
      return Names;
   end Stopped_Names;

   procedure Lift (S : Store; Name : String; Ok : out Boolean) is
   begin
      Ok :=
        Is_Stopped (S, Name)
        and then Posix.Unlink (Under (S, "stopped/" & Name));
   end Lift;

   ----------
   -- Note --
   ----------

   procedure Note (S : Store; Line : String; Compiled : Boolean := False) is
      Unused : Boolean;
   begin
      if Is_Open (S) then
         Files.Append (Journal_Path (S, Compiled), Line & ASCII.LF, Unused);
      end if;
   end Note;

   -------------
   -- Text_Of --
   -------------

   function Text_Of (Items : Inputs.Item_Lists.Vector) return Text is
      Result : Text;
   begin
      for I of Items loop
         Ada.Strings.Unbounded.Append
           (Result,
            Records.Image (I.Kind, To_String (I.Name))
            & Records.Image (Records.Content, To_String (I.Value)));
      end loop;
      return Result;
   end Text_Of;

   -----------------
   -- Keep_Inputs --
   -----------------

   procedure Keep_Inputs
     (S : Store; Name : String; Items : Inputs.Item_Lists.Vector)
   is
      Unused : Boolean;
   begin
      if Is_Open (S) then
         Unused :=
           Posix.Rename
             (Under (S, "last/" & Name), Under (S, "previous/" & Name));
         Files.Replace
           (Under (S, "last/" & Name), To_String (Text_Of (Items)), Unused);
      end if;
   end Keep_Inputs;

   -----------------
   -- Read_Inputs --
   -----------------

   procedure Read_Inputs
     (Path : String; Items : out Inputs.Item_Lists.Vector; Ok : out Boolean)
   is
      Whole                        : Files.Text_Access;
      From                         : Positive := 1;
      Kind, Second                 : Records.Kind;
      First, Last, First_2, Last_2 : Natural;
   begin
      Items.Clear;
      Files.Read_Whole (Path, Max_Inputs, Whole, Ok);
      if not Ok then
         return;
      end if;
      while Ok and then From <= Whole'Last loop
         Records.Next (Whole.all, From, Kind, First, Last, Ok);
         if Ok then
            Records.Next (Whole.all, Last + 1, Second, First_2, Last_2, Ok);
            Ok := Ok and then Second = Records.Content;
         end if;
         if Ok then
            Items.Append
              (Inputs.Item'
                 (Kind, +Whole (First .. Last), +Whole (First_2 .. Last_2)));
            From := Last_2 + 1;
         end if;
      end loop;
      Files.Free (Whole);
   end Read_Inputs;

   -----------------
   -- Last_Inputs --
   -----------------

   procedure Last_Inputs
     (S              : Store;
      Name           : String;
      Last, Previous : out Inputs.Item_Lists.Vector;
      Ok             : out Boolean)
   is
      Before : Boolean;
   begin
      Read_Inputs (Under (S, "last/" & Name), Last, Ok);
      Read_Inputs (Under (S, "previous/" & Name), Previous, Before);
      Ok := Ok and then Before;
   end Last_Inputs;

   ---------------
   -- Work_Path --
   ---------------

   function Work_Path (S : Store) return String is
      Process : constant String :=
        Integer'Image (OS.Pid_To_Integer (OS.Current_Process_Id));
   begin
      return Under (S, "work/" & Process (Process'First + 1 .. Process'Last));
   end Work_Path;

   function New_Work (S : Store) return String is
      Path   : constant String := Work_Path (S);
      Unused : Boolean;
   begin
      if not Is_Open (S) then
         return "";
      end if;
      Files.Remove_Tree (Path, Unused);
      return (if Posix.Make_Folder (Path, Private_Folder) then Path else "");
   end New_Work;

   procedure End_Work (S : Store) is
      Unused : Boolean;
   begin
      Files.Remove_Tree (Work_Path (S), Unused);
   end End_Work;

end Adacache.Shell.Stores;
