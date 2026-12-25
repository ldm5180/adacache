with Ada.Characters.Latin_1;
with Ada.Environment_Variables;
with Ada.Exceptions;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with GNAT.OS_Lib;
with GNAT.SHA256;

with Adacache.Elf;
with Adacache.Entries;
with Adacache.Loader_Lines;
with Adacache.Shell.Files;
with Adacache.Shell.Processes;

package body Adacache.Shell.Inputs is

   use type Files.File_Kind;
   use type Records.Kind;

   package Environment renames Ada.Environment_Variables;
   package Fixed renames Ada.Strings.Fixed;
   package Unbounded renames Ada.Strings.Unbounded;

   New_Line : constant Character := Ada.Characters.Latin_1.LF;

   --  Raised here alone, with the problem's text, and caught in Gather.
   Cannot : exception;

   --  Small files of the kernel's, and what the loader prints.
   Small_File : constant := 2**20;

   type State is limited record
      Result : Gathered;
      Traces : GNAT.SHA256.Context;
   end record;

   ---------
   -- Add --
   ---------

   procedure Add (S : in out State; Kind : Records.Kind; Name, Value : String)
   is
   begin
      if Name'Length > Records.Max_Content
        or else Value'Length > Records.Max_Content
      then
         raise Cannot with "an input is too long";
      end if;
      S.Result.Items.Append (Item'(Kind, +Name, +Value));
   end Add;

   procedure Trace (S : in out State; Place : String; Found : Files.Status) is
   begin
      GNAT.SHA256.Update (S.Traces, Place & ' ' & Files.Stamp (Found));
   end Trace;

   ----------
   -- Show --
   ----------

   procedure Show (S : in out State; Source, Place : String) is
   begin
      S.Result.Box.Shown.Append (Boxes.Bind'(+Source, +Place));
   end Show;

   function Is_Shown (S : State; Place : String) return Boolean
   is (for some B of S.Result.Box.Shown => B.Place = Place);

   --------------
   -- Add_File --
   --------------

   --  Its digest and its permissions.
   procedure Add_File
     (S             : in out State;
      Kind          : Records.Kind;
      Source, Place : String;
      Found         : Files.Status)
   is
      Hex : Digest_Text;
      Ok  : Boolean;
   begin
      Trace (S, Place, Found);
      Files.Digest (Source, Hex, Ok);
      if not Ok then
         raise Cannot with Place & " cannot be read";
      end if;
      Add (S, Kind, Place, Hex);
      Add
        (S,
         Records.Permissions,
         Place,
         Found.Mode'Image & Found.Owner'Image & Found.Group'Image);
   end Add_File;

   --------------
   -- Add_Tree --
   --------------

   procedure Add_Tree (S : in out State; Source, Place : String) is
      Found : constant Files.Status := Files.Look (Source);

      procedure Add_Folder is
         Names : Word_List;
         Ok    : Boolean;
      begin
         Trace (S, Place, Found);
         Files.Names_In (Source, Names, Ok);
         if not Ok then
            raise Cannot with Place & " cannot be listed";
         end if;
         Add
           (S,
            Records.Folder,
            Place,
            Found.Mode'Image & Found.Owner'Image & Found.Group'Image);
         for Name of Names loop
            Add_Tree (S, Source & "/" & Name, Place & "/" & Name);
         end loop;
      end Add_Folder;
   begin
      case Found.Kind is
         when Files.Ordinary =>
            Add_File (S, Records.File, Source, Place, Found);

         when Files.Folder   =>
            Add_Folder;

         when Files.Link     =>
            Trace (S, Place, Found);
            Add (S, Records.Link, Place, Files.Target (Source));

         when Files.Missing  =>
            raise Cannot with Place & " does not exist";

         when Files.Other    =>
            raise Cannot with Place & " is neither a file nor a folder";
      end case;
   end Add_Tree;

   --------------
   -- Real_Of --
   --------------

   --  Where Place really is.  A link at Place itself is an input too.
   function Real_Of (S : in out State; Place : String) return String is
      Found : constant Files.Status := Files.Look (Place);
   begin
      if Found.Kind = Files.Link then
         Trace (S, Place, Found);
         Add (S, Records.Link, Place, Files.Target (Place));
      end if;
      return Files.Resolved (Place);
   end Real_Of;

   --------------
   -- Add_Read --
   --------------

   procedure Add_Read (S : in out State; Place : String) is
      Source : constant String := Real_Of (S, Place);
   begin
      if Source = "/"
        or else Boxes.Overlap ("/proc", Source)
        or else Boxes.Overlap ("/proc", Place)
      then
         raise Cannot with Place & " cannot be an input";
      end if;
      Add_Tree (S, Source, Place);
      Show (S, Source, Place);
   end Add_Read;

   --  A file of the system's that a command may need, if it is there.
   procedure Add_System (S : in out State; Place : String) is
   begin
      if Is_Shown (S, Place) then
         return;
      elsif Files.Look (Files.Resolved (Place)).Kind = Files.Ordinary then
         Add_Read (S, Place);
      else
         Add (S, Records.Zone, Place, "none");
      end if;
   end Add_System;

   ---------------
   -- Loader_Of --
   ---------------

   --  The dynamic loader a program asks for, "" for a static one.
   function Loader_Of (Source, Place : String) return String is
      Head  : constant String := Files.Part_Of (Source, 0, Elf.Head_Size);
      Table : Elf.Table_Place;
      Found : Elf.Interpreter_Place;
   begin
      if Head'Length = Elf.Head_Size then
         Table := Elf.Program_Table (Head);
      end if;
      if Table.Ok then
         declare
            Size : constant Natural := Table.Count * Elf.Entry_Size;
            Text : constant String :=
              Files.Part_Of (Source, Table.Offset, Size);
         begin
            if Text'Length = Size then
               Found := Elf.Interpreter (Text);
            end if;
         end;
      end if;
      if not Found.Ok then
         raise Cannot with Place & " is not a program this can sandbox";
      elsif not Found.Dynamic then
         return "";
      end if;
      return
         Path : constant String :=
           Files.Part_Of (Source, Found.Offset, Found.Length - 1);
   end Loader_Of;

   -----------------
   -- Add_Library --
   -----------------

   procedure Add_Library (S : in out State; Path : String) is
      Place : constant String := Files.Absolute (Path, "/");
   begin
      if not Is_Shown (S, Place) then
         declare
            Source : constant String := Real_Of (S, Place);
         begin
            Add_File (S, Records.Library, Source, Place, Files.Look (Source));
            Show (S, Source, Place);
         end;
      end if;
   end Add_Library;

   -------------------
   -- Add_Libraries --
   -------------------

   --  Every library the loader would load for the program at Place.
   procedure Add_Libraries (S : in out State; Loader, Place : String) is
      Answer      : Text;
      Ok          : Boolean;
      First, Last : Natural;
   begin
      Processes.Ask
        (Loader,
         [Loader, "--list", Place],
         S.Result.Box.Variables,
         Answer,
         Ok);
      if not Ok then
         raise Cannot with Place & ": its libraries cannot be listed";
      end if;
      First := 1;
      while First <= Unbounded.Length (Answer) loop
         Last := Unbounded.Index (Answer, [1 => New_Line], First);
         Last := (if Last = 0 then Unbounded.Length (Answer) + 1 else Last);
         declare
            Line  : constant String (1 .. Last - First) :=
              Unbounded.Slice (Answer, First, Last - 1);
            Found : constant Loader_Lines.Line_Found :=
              Loader_Lines.Read (Line);
         begin
            case Found.Kind is
               when Loader_Lines.Library    =>
                  Add_Library (S, Line (Found.First .. Found.Last));

               when Loader_Lines.Kernel_Own =>
                  null;

               when Loader_Lines.Missing    =>
                  raise Cannot with Place & " lacks a library:" & Line;

               when Loader_Lines.Strange    =>
                  raise Cannot with Place & ": the loader says " & Line;
            end case;
         end;
         First := Last + 1;
      end loop;
   end Add_Libraries;

   -----------------
   -- Add_Program --
   -----------------

   procedure Add_Program (S : in out State; Place : String) is
      Source : constant String := Real_Of (S, Place);
      Found  : constant Files.Status := Files.Look (Source);
   begin
      if Found.Kind /= Files.Ordinary then
         raise Cannot with Place & " is not a file";
      end if;
      Add_File (S, Records.Program, Source, Place, Found);
      Show (S, Source, Place);
      declare
         Loader : constant String := Loader_Of (Source, Place);
      begin
         if Loader /= "" then
            Add_Library (S, Loader);
            Add_Libraries (S, Loader, Place);
         end if;
      end;
   end Add_Program;

   -------------------
   -- Add_Variables --
   -------------------

   procedure Add_Variables (S : in out State; Names : Word_List) is
   begin
      for Name of Names loop
         if Name = "" or else Fixed.Index (Name, "=") > 0 then
            raise Cannot with "'" & Name & "' cannot be a variable";
         elsif Environment.Exists (Name) then
            Add (S, Records.Variable, Name, Environment.Value (Name));
            S.Result.Box.Variables.Append
              (Name & "=" & Environment.Value (Name));
         else
            Add (S, Records.Unset_Variable, Name, "");
         end if;
      end loop;
   end Add_Variables;

   -------------
   -- Text_Of --
   -------------

   function Text_Of (Path : String) return String is
      Whole : Files.Text_Access;
      Ok    : Boolean;
   begin
      Files.Read_Whole (Path, Small_File, Whole, Ok);
      if not Ok then
         raise Cannot with Path & " cannot be read";
      end if;
      return Result : constant String := Whole.all do
         Files.Free (Whole);
      end return;
   end Text_Of;

   ----------------
   -- Lines_With --
   ----------------

   --  Whole's lines, up to the first empty one, that begin with a word of
   --  Starts.
   function Lines_With (Whole : String; Starts : Word_List) return String is
      Result : Text;
      First  : Positive := Whole'First;
      Last   : Natural;
   begin
      while First <= Whole'Last loop
         Last := Fixed.Index (Whole, [1 => New_Line], First);
         Last := (if Last = 0 then Whole'Last + 1 else Last);
         exit when Last = First;
         for Start of Starts loop
            if Fixed.Head (Whole (First .. Last - 1), Start'Length) = Start
            then
               Unbounded.Append (Result, Whole (First .. Last - 1) & New_Line);
            end if;
         end loop;
         First := Last + 1;
      end loop;
      return To_String (Result);
   end Lines_With;

   -----------------
   -- Add_Machine --
   -----------------

   procedure Add_Machine (S : in out State) is
      Process   : constant String := Text_Of ("/proc/self/status");
      --  The clock's present speed is there too, and is no one's identity.
      Processor : constant String :=
        Lines_With
          (Text_Of ("/proc/cpuinfo"),
           ["vendor_id",
            "cpu family",
            "model",
            "stepping",
            "microcode",
            "flags",
            "CPU ",
            "Features"]);
   begin
      if Processor = "" then
         raise Cannot with "the processor cannot be told";
      end if;
      Add (S, Records.Machine, "processor", Processor);
      Add
        (S,
         Records.Machine,
         "processors online",
         Text_Of ("/sys/devices/system/cpu/online"));
      Add
        (S,
         Records.Machine,
         "processors allowed",
         Lines_With (Process, ["Cpus_allowed:"]));
      Add
        (S,
         Records.Machine,
         "user",
         Lines_With (Process, ["Uid:", "Gid:", "Groups:"]));
      Add (S, Records.Machine, "limits", Text_Of ("/proc/self/limits"));
      Add
        (S,
         Records.Machine,
         "kernel release",
         Text_Of ("/proc/sys/kernel/osrelease"));
      Add
        (S,
         Records.Machine,
         "kernel version",
         Text_Of ("/proc/sys/kernel/version"));
   end Add_Machine;

   ------------
   -- Hashed --
   ------------

   function Hashed (Path : String) return Digest_Text is
      Hex : Digest_Text;
      Ok  : Boolean;
   begin
      Files.Digest (Path, Hex, Ok);
      if not Ok then
         raise Cannot with Path & " cannot be read";
      end if;
      return Hex;
   end Hashed;

   -------------
   -- Add_Own --
   -------------

   --  This program and the sandbox: another of either is another key.
   procedure Add_Own (S : in out State; Name : Text) is
      Options : Text;
   begin
      Add (S, Records.Command_Name, "name", To_String (Name));
      Add (S, Records.Format, "format", Entries.Current);
      Add (S, Records.Tool, "adacache", Hashed ("/proc/self/exe"));
      for Word of Boxes.Fixed_Options loop
         Unbounded.Append (Options, " " & Word);
      end loop;
      Add
        (S,
         Records.Box,
         "sandbox",
         Hashed (Boxes.Program) & To_String (Options));
   end Add_Own;

   ----------------
   -- Add_Writes --
   ----------------

   procedure Add_Writes (S : in out State; R : Request) is
      Dir : constant String := To_String (R.Working_Dir);
   begin
      for Path of R.Writes loop
         declare
            Place : constant String := Files.Absolute (Path, Dir);
         begin
            if (for some B of S.Result.Box.Shown =>
                  Boxes.Overlap (Place, To_String (B.Place)))
              or else (for some W of S.Result.Writes =>
                         Boxes.Overlap (Place, W))
              or else Boxes.Overlap (Place, "/dev")
              or else Boxes.Overlap (Place, "/proc")
            then
               raise Cannot
                 with
                   Place
                   & " cannot be written: it holds an input, or is in one";
            end if;
            Add (S, Records.Writable, Place, "");
            S.Result.Writes.Append (Place);
         end;
      end loop;
   end Add_Writes;

   --------------
   -- Add_Proc --
   --------------

   --  Each thing in /proc that is no process is hidden by name, from this
   --  kernel's own list.  A link there leads to the command's own.
   procedure Add_Proc (S : in out State) is
      Names : Word_List;
      Ok    : Boolean;
      Shut  : Text;
   begin
      Files.Names_In ("/proc", Names, Ok);
      if not Ok then
         raise Cannot with "/proc cannot be listed";
      end if;
      S.Result.Box.Own_Proc := True;
      for Name of Names loop
         if Name (Name'First) not in '0' .. '9' then
            case Files.Look ("/proc/" & Name).Kind is
               when Files.Link   =>
                  null;

               when Files.Folder =>
                  S.Result.Box.Emptied.Append ("/proc/" & Name);

               when others       =>
                  --  A device shown without leave to open it.
                  S.Result.Box.Hidden.Append
                    (Boxes.Bind'(+"/dev/null", +("/proc/" & Name)));
            end case;
            Unbounded.Append (Shut, " " & Name);
         end if;
      end loop;
      Add (S, Records.Box, "its own /proc, less", To_String (Shut));
   end Add_Proc;

   -----------------
   -- Add_Command --
   -----------------

   --  The program by its path, whichever way it was named, and each word.
   procedure Add_Command (S : in out State; R : Request) is
      Dir     : constant String := To_String (R.Working_Dir);
      Command : Word_List := R.Command;
      Found   : GNAT.OS_Lib.String_Access;

      use type GNAT.OS_Lib.String_Access;
   begin
      if Command.Is_Empty then
         raise Cannot with "there is no command";
      elsif Fixed.Index (Command (1), "/") = 0 then
         Found := GNAT.OS_Lib.Locate_Exec_On_Path (Command (1));
         if Found = null then
            raise Cannot with Command (1) & " is not on the path";
         end if;
         Command.Replace_Element (1, Found.all);
         GNAT.OS_Lib.Free (Found);
      end if;
      S.Result.Box.Command := Command;
      S.Result.Box.Working_Dir := R.Working_Dir;
      S.Result.Box.Program := +Files.Absolute (Command (1), Dir);
      Add (S, Records.Working_Dir, "working folder", Dir);
      for I in 1 .. Natural (Command.Length) loop
         Add (S, Records.Argument, "argument" & I'Image, Command (I));
      end loop;
      Add_Program (S, To_String (S.Result.Box.Program));
   end Add_Command;

   ------------
   -- Key_Of --
   ------------

   function Key_Of (Items : Item_Lists.Vector) return Digest_Text is
      Hash : GNAT.SHA256.Context;
   begin
      for I of Items loop
         GNAT.SHA256.Update (Hash, Records.Image (I.Kind, To_String (I.Name)));
         GNAT.SHA256.Update
           (Hash, Records.Image (Records.Content, To_String (I.Value)));
      end loop;
      return GNAT.SHA256.Digest (Hash);
   end Key_Of;

   ------------
   -- Gather --
   ------------

   function Gather (R : Request) return Gathered is
      S   : State;
      Dir : constant String := To_String (R.Working_Dir);
   begin
      Add_Own (S, R.Name);
      Add_Machine (S);
      --  Before any program: the loader is asked under these.
      Add_Variables (S, R.Variables);
      for Path of R.Reads loop
         Add_Read (S, Files.Absolute (Path, Dir));
      end loop;
      Add_Command (S, R);
      for Path of R.Tools loop
         Add_Program (S, Files.Absolute (Path, Dir));
      end loop;
      Add_System (S, "/etc/localtime");
      Add_System (S, "/etc/timezone");
      Add_System (S, "/etc/ld.so.cache");
      if R.Own_Proc then
         Add_Proc (S);
      end if;
      Add_Writes (S, R);
      S.Result.Key := Key_Of (S.Result.Items);
      S.Result.Stamp := GNAT.SHA256.Digest (S.Traces);
      S.Result.Ok := True;
      return S.Result;
   exception
      when E : Cannot =>
         S.Result.Problem := +Ada.Exceptions.Exception_Message (E);
         return S.Result;
   end Gather;

end Adacache.Shell.Inputs;
