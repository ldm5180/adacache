with Ada.Environment_Variables;
with Ada.Exceptions;
with Ada.Strings.Unbounded;
with GNAT.SHA256;

with Adacache.Compile_Entries;
with Adacache.Records;
with Adacache.Shell.Files;
with Adacache.Shell.Roots;
with Adacache.Switches;

with Adacache_Config;

package body Adacache.Shell.Asks is

   use type Files.File_Kind;
   use type Files.Text_Access;

   package Environment renames Ada.Environment_Variables;

   LF : constant Character := ASCII.LF;

   --  Raised here alone, with the problem's text, and caught in Read.
   Cannot : exception;

   --  More than any file of pragmas, folders or units.
   Max_File : constant := 2**24;

   Search_File : constant String := "ADA_PRJ_INCLUDE_FILE";

   --  GCC or GNAT obeys these when it compiles, and what they say is not in
   --  the key.  LIBRARY_PATH, which Alire sets, is for linking alone.
   function Disturbing return Word_List
   is (["ADA_INCLUDE_PATH",
        "ADA_OBJECTS_PATH",
        "GCC_EXEC_PREFIX",
        "COMPILER_PATH",
        "GCC_COMPARE_DEBUG",
        "DEPENDENCIES_OUTPUT",
        "SUNPRO_DEPENDENCIES",
        "SOURCE_DATE_EPOCH"]);

   type State is limited record
      A       : Ask;
      Command : Switches.Command;
      Source  : Text;       --  whole
      Hash    : GNAT.SHA256.Context;
   end record;

   package Sorting is new Word_Lists.Generic_Sorting;

   procedure Add (S : in out State; Kind : Records.Kind; Content : String) is
   begin
      if Content'Length > Records.Max_Content then
         raise Cannot with "a part of the command is too long";
      end if;
      GNAT.SHA256.Update (S.Hash, Records.Image (Kind, Content));
   end Add;

   -------------
   -- Text_Of --
   -------------

   function Text_Of (Path : String) return String is
      Whole : Files.Text_Access;
      Ok    : Boolean;
   begin
      Files.Read_Whole (Path, Max_File, Whole, Ok);
      if not Ok then
         raise Cannot with Path & " cannot be read";
      end if;
      return Result : constant String := Whole.all do
         Files.Free (Whole);
      end return;
   end Text_Of;

   function Lines_Of (Path : String) return Word_List is
      Text  : constant String := Text_Of (Path);
      First : Positive := 1;
   begin
      return Lines : Word_List do
         for I in Text'Range loop
            if Text (I) = LF then
               Lines.Append (Text (First .. I - 1));
               First := I + 1;
            end if;
         end loop;
         if First <= Text'Last then
            Lines.Append (Text (First .. Text'Last));
         end if;
      end return;
   end Lines_Of;

   -----------------
   -- Add_Mapping --
   -----------------

   --  Three lines a unit: its name, its file's name, the file's path.  Every
   --  build writes them in an order of its own.
   procedure Add_Mapping (S : in out State; Path, Root : String) is
      Lines : constant Word_List := Lines_Of (Path);
      Units : Word_List;
      I     : Positive := 1;
   begin
      if Natural (Lines.Length) mod 3 /= 0 then
         raise Cannot with "the mapping file does not read";
      end if;
      while I < Natural (Lines.Length) loop
         Units.Append
           (Lines (I)
            & LF
            & Lines (I + 1)
            & LF
            & Roots.Rooted (Lines (I + 2), Root));
         S.A.Places.Include (Lines (I + 1), Lines (I + 2));
         I := I + 3;
      end loop;
      Sorting.Sort (Units);
      for Unit of Units loop
         Add (S, Records.Link, Unit);
      end loop;
   end Add_Mapping;

   ----------------
   -- Add_Folder --
   ----------------

   function Is_Ada (Name : String) return Boolean
   is (Name'Length > 4
       and then Name (Name'Last - 3 .. Name'Last) in ".ads" | ".adb");

   --  A folder that sources are looked for in, and what is there to find.
   procedure Add_Folder (S : in out State; Path, Root : String) is
      Names : Word_List;
      Ok    : Boolean;
   begin
      Files.Names_In (Path, Names, Ok);
      Add (S, Records.Folder, (if Ok then Roots.Rooted (Path, Root) else ""));
      for Name of Names loop
         if Is_Ada (Name) then
            Add (S, Records.File, Name);
         end if;
      end loop;
      S.A.Folders.Append (Path);
   end Add_Folder;

   --------------
   -- Add_Word --
   --------------

   procedure Add_Word (S : in out State; Word, Working_Dir, Root : String) is
      Kind : Switches.Kind;

      function Path_After (Head : String) return String
      is (Files.Absolute
            (Word (Word'First + Head'Length .. Word'Last), Working_Dir));

   begin
      Switches.Take (S.Command, Word, Kind);
      case Kind is
         when Switches.Plain | Switches.Language =>
            Add (S, Records.Argument, Word);

         when Switches.Config_File               =>
            Add (S, Records.Argument, Switches.Config_Head);
            Add
              (S,
               Records.Content,
               Text_Of (Path_After (Switches.Config_Head)));

         when Switches.Mapping_File              =>
            Add (S, Records.Argument, Switches.Mapping_Head);
            Add_Mapping (S, Path_After (Switches.Mapping_Head), Root);

         when Switches.Folder                    =>
            Add (S, Records.Argument, Switches.Folder_Head);
            Add_Folder (S, Path_After (Switches.Folder_Head), Root);

         when Switches.Source                    =>
            S.Source := +Files.Absolute (Word, Working_Dir);
            Add
              (S, Records.Program, Roots.Rooted (To_String (S.Source), Root));

         when Switches.Refused                   =>
            raise Cannot with "'" & Word & "' is not a switch it knows";
      end case;
   end Add_Word;

   ---------------------
   -- Add_Environment --
   ---------------------

   procedure Add_Environment (S : in out State; Root : String) is
   begin
      for Name of Disturbing loop
         if Environment.Exists (Name) then
            raise Cannot with Name & " is set";
         end if;
      end loop;
      for Name of Word_List'["PATH", "TMPDIR", Search_File] loop
         if Environment.Exists (Name) then
            S.A.Environment.Append (Name & "=" & Environment.Value (Name));
         end if;
      end loop;
      if Environment.Value (Search_File, "") /= "" then
         Add (S, Records.Variable, Search_File);
         for Line of Lines_Of (Environment.Value (Search_File)) loop
            if Line /= "" then
               Add_Folder (S, Line, Root);
            end if;
         end loop;
      end if;
   end Add_Environment;

   --------------
   -- Set_Unit --
   --------------

   --  The source given is the one compiled, whatever else has its name, and
   --  its folder is the first to be searched.
   procedure Set_Unit (S : in out State; Root : String) is
      Whole : constant String := To_String (S.Source);
      Slash : constant Natural :=
        Ada.Strings.Unbounded.Index (S.Source, "/", Ada.Strings.Backward);
      Name  : constant String := Whole (Slash + 1 .. Whole'Last);
      Rest  : constant Word_List := S.A.Folders;
   begin
      S.A.Unit := +Name;
      S.A.Stem := +Name (Name'First .. Name'Last - 4);
      S.A.Places.Include (Name, Whole);
      S.A.Folders.Clear;
      Add_Folder
        (S, (if Slash = 1 then "/" else Whole (1 .. Slash - 1)), Root);
      S.A.Folders.Append_Vector (Rest);
   end Set_Unit;

   ----------
   -- Read --
   ----------

   function Read
     (Root, Working_Dir : String;
      Command           : Word_List;
      Compiler          : Compilers.Compiler) return Ask
   is
      S : State;
   begin
      S.A.Root := +Root;
      Add (S, Records.Format, Compile_Entries.Current);
      Add (S, Records.Tool, Adacache_Config.Crate_Version);
      Add (S, Records.Program, Compiler.Digest);
      Add (S, Records.Working_Dir, Roots.Rooted (Working_Dir, Root));
      Add (S, Records.Box, (if Root = "" then "" else "rooted"));
      for I in 2 .. Command.Last_Index loop
         Add_Word (S, Command (I), Working_Dir, Root);
      end loop;
      if not Switches.Is_One_Compile (S.Command) then
         raise Cannot with "it is not one compile of one Ada unit";
      end if;
      Add_Environment (S, Root);
      Set_Unit (S, Root);
      S.A.Folders.Append (To_String (Compiler.Runtime));
      S.A.Key := GNAT.SHA256.Digest (S.Hash);
      S.A.Ok := True;
      return S.A;
   exception
      when Problem : Cannot =>
         return
           (Problem => +Ada.Exceptions.Exception_Message (Problem),
            others  => <>);
   end Read;

   --------------
   -- Place_Of --
   --------------

   function Place_Of (A : Ask; Name : String) return String is
      Mapped : constant Path_Maps.Cursor := A.Places.Find (Name);
      Whole  : constant String := Roots.Unrooted (Name, To_String (A.Root));
   begin
      if Name /= "" and then Whole (Whole'First) = '/' then
         return Whole;
      end if;
      if Path_Maps.Has_Element (Mapped) then
         declare
            Path : constant String := Path_Maps.Element (Mapped);
         begin
            if Files.Look (Path).Kind in Files.Ordinary | Files.Link then
               return Path;
            end if;
         end;
      end if;
      for Folder of A.Folders loop
         declare
            Path : constant String := Folder & "/" & Name;
         begin
            if Files.Look (Path).Kind in Files.Ordinary | Files.Link then
               return Path;
            end if;
         end;
      end loop;
      return "";
   end Place_Of;

end Adacache.Shell.Asks;
