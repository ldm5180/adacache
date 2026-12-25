with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;

with Adacache.Ali_Lines;
with Adacache.Compile_Entries;
with Adacache.Dates;
with Adacache.Journal;
with Adacache.Names;
with Adacache.Numbers;
with Adacache.Shell.Ali_Texts;
with Adacache.Shell.Asks;
with Adacache.Shell.Clocks;
with Adacache.Shell.Compile_Stores;
with Adacache.Shell.Compilers;
with Adacache.Shell.Files;
with Adacache.Shell.Posix;
with Adacache.Shell.Processes;
with Adacache.Switches;

package body Adacache.Shell.Compiles is

   package Fixed renames Ada.Strings.Fixed;
   package Unbounded renames Ada.Strings.Unbounded;

   use type Files.File_Kind;
   use type Files.Text_Access;
   use type Settings.Run_Mode;
   use type Switches.Kind;

   --  The most that stored compiles may take, and what leads to them.
   Most_Objects : constant := 5 * 2**30;
   Most_Lists   : constant := 2**28;

   --  GNAT.Source_Info, which declares the functions that tell the date and
   --  the time.  A source that uses one names it itself.
   Declares_Dates : constant String := "g-souinf.ads";

   --  What a compile made, as it would be stored.
   type Made is record
      Ok      : Boolean := False;
      Problem : Text;                --  why it cannot be stored
      Key     : Digest_Text := [others => '0'];
      Sources : Word_List;
      Ali     : Text;                --  blank
      Object  : Files.Text_Access;
   end record;

   function Path (R : Request; A : Asks.Ask; Extension : String) return String
   is (To_String (R.Working_Dir) & "/" & To_String (A.Stem) & Extension);

   -----------
   -- Serve --
   -----------

   --  The .ali and then the object, as GNAT writes them: gprbuild compiles
   --  again when the object is the older.  The one that is there goes first,
   --  so that it is never found beside an .ali that is not its own.
   procedure Serve
     (R    : Request;
      A    : Asks.Ask;
      From : Compile_Stores.Stored;
      Ok   : out Boolean)
   is
      Object : constant String := Path (R, A, ".o");
   begin
      Ok :=
        Files.Look (Object).Kind = Files.Missing or else Posix.Unlink (Object);
      if Ok then
         Files.Replace
           (Path (R, A, ".ali"),
            Ali_Texts.Filled
              (To_String (From.Ali), To_String (R.Root), From.Times),
            Ok,
            Files.Shared_File);
      end if;
      if Ok then
         Files.Replace (Object, From.Object.all, Ok, Files.Shared_File);
      end if;
   end Serve;

   -------------------
   -- May_Tell_Date --
   -------------------

   --  One that cannot be read may.
   function May_Tell_Date (Path : String) return Boolean is
      Whole : Files.Text_Access;
      Ok    : Boolean;
   begin
      Files.Read_Whole (Path, Compile_Entries.Max_Part, Whole, Ok);
      return
         Result : constant Boolean := not Ok or else Dates.May_Tell (Whole.all)
      do
         Files.Free (Whole);
      end return;
   end May_Tell_Date;

   -----------------
   -- Check_Sources --
   -----------------

   --  Each source the .ali names is the file this would find, by its time,
   --  and has not changed since Start.
   procedure Check_Sources
     (A     : Asks.Ask;
      Said  : Ali_Texts.Ali;
      Start : Files.Status;
      M     : in out Made) is
   begin
      for I in 1 .. Said.Sources.Last_Index loop
         declare
            Name  : constant String := Said.Sources (I);
            Place : constant String := Asks.Place_Of (A, Name);
            Found : constant Files.Status :=
              (if Place = ""
               then (others => <>)
               else Files.Look (Files.Resolved (Place)));
         begin
            if Name /= Declares_Dates and then May_Tell_Date (Place) then
               M.Problem := +(Name & " may put the date or the time in it");
            elsif Found.Kind /= Files.Ordinary
              or else Ali_Texts.Time_Of (Found.Modified) /= Said.Times (I)
            then
               M.Problem := +(Name & " is not where it was looked for");
            elsif not Files.Is_Older (Found, Start) then
               M.Problem := +(Name & " changed as it was read");
            end if;
         end;
         exit when M.Problem /= "";
      end loop;
   end Check_Sources;

   ----------
   -- Take --
   ----------

   --  What a compile that went well left behind.  The switches that were
   --  added are taken out of its .ali, whatever else is found.
   procedure Take
     (R : Request; A : Asks.Ask; Start : Files.Status; M : out Made)
   is
      Root  : constant String := To_String (R.Root);
      Whole : Files.Text_Access;
      Said  : Ali_Texts.Ali;
      Times : Word_List;
      Ok    : Boolean;
   begin
      M := (others => <>);
      Files.Read_Whole
        (Path (R, A, ".ali"), Compile_Entries.Max_Part, Whole, Ok);
      if Ok then
         Said := Ali_Texts.Read (Whole.all, Root);
         Files.Free (Whole);
      end if;
      if not Said.Ok then
         M.Problem := +"its .ali does not read";
         return;
      end if;
      Files.Replace
        (Path (R, A, ".ali"),
         Ali_Texts.Filled (To_String (Said.Blank), Root, Said.Times),
         Ok,
         Files.Shared_File);
      Posix.Touch (Path (R, A, ".o"));
      M.Sources := Said.Sources;
      M.Ali := Said.Blank;
      Compile_Stores.Make_Key (A, M.Sources, M.Key, Times, Ok);
      if not Ok then
         M.Problem := +"a source cannot be read";
         return;
      end if;
      --  After they are hashed: what has not changed until now is what was
      --  hashed and what was compiled.
      Check_Sources (A, Said, Start, M);
      if M.Problem /= "" then
         return;
      end if;
      Files.Read_Whole
        (Path (R, A, ".o"), Compile_Entries.Max_Part, M.Object, M.Ok);
      if not M.Ok then
         M.Problem := +"its object is too large";
      elsif Root /= ""
        and then (Fixed.Index (M.Object.all, Root) > 0
                  or else Unbounded.Index (M.Ali, Root) > 0)
      then
         M.Ok := False;
         M.Problem := +"it names the root";
      end if;
   end Take;

   ----------------------
   -- Give_Own_Mapping --
   ----------------------

   --  GNAT writes units it finds into the mapping file, which all compiles of
   --  a build share.  This one gets a copy, so that the file stays what was
   --  hashed, and is never read half written.
   procedure Give_Own_Mapping
     (Words : in out Word_List; Work : String; Ok : out Boolean)
   is
      Copy : constant String := Work & "/map";

      procedure Copy_From (Path : String) is
         Whole : Files.Text_Access;
      begin
         Files.Read_Whole (Path, Compile_Entries.Max_Part, Whole, Ok);
         if Ok then
            Files.Replace (Copy, Whole.all, Ok);
            Files.Free (Whole);
         end if;
      end Copy_From;

   begin
      Ok := True;
      for I in 1 .. Words.Last_Index loop
         declare
            Word : constant String := Words (I);
         begin
            if Switches.Judge (Word) = Switches.Mapping_File then
               Copy_From
                 (Word (Switches.Mapping_Head'Length + 1 .. Word'Last));
               Words.Replace_Element (I, Switches.Mapping_Head & Copy);
            end if;
         end;
         exit when not Ok;
      end loop;
   end Give_Own_Mapping;

   -------------
   -- Compile --
   -------------

   --  Runs the compiler.  Silent: it had nothing to say.
   procedure Compile
     (R      : Request;
      A      : Asks.Ask;
      Work   : String;
      Code   : out Integer;
      Silent : out Boolean)
   is
      Words : Word_List := R.Command;
      Root  : constant String := To_String (R.Root);
      Ok    : Boolean;
   begin
      Give_Own_Mapping (Words, Work, Ok);
      if not Ok then
         Code := Processes.Not_Started;
         Silent := False;
         return;
      end if;
      Words.Append (Ali_Lines.Quiet_Switch);
      if Root /= "" then
         Words.Append (Ali_Lines.Map_Switch & Root & "=.");
      end if;
      Code :=
        Processes.Run
          (R.Command.First_Element,
           Words,
           A.Environment,
           Work & "/out",
           Work & "/err",
           Echo     => False,
           Own_Mask => True);
      Processes.Show (Work & "/out", Work & "/err");
      Silent :=
        Files.Look (Work & "/out").Size = 0
        and then Files.Look (Work & "/err").Size = 0;
   end Compile;

   ----------
   -- Note --
   ----------

   procedure Note
     (S            : Stores.Store;
      A            : Asks.Ask;
      R            : Request;
      O            : Ended;
      Took, Looked : Numbers.Count)
   is
      Last   : constant String := R.Command.Last_Element;
      Unit   : constant String :=
        (if A.Unit /= ""
         then To_String (A.Unit)
         else
           Last
             (Last'First
              + Ada.Strings.Unbounded.Index (+Last, "/", Ada.Strings.Backward)
              .. Last'Last));
      Name   : constant String :=
        (if Names.Is_Name (Unit) then Unit else "strange");
      Unused : Boolean;
   begin
      Stores.Note
        (S,
         Journal.Image
           ((At_Moment => Clocks.Now,
             Judged    => O.Judged,
             Code      =>
               (if O.Code in Journal.Exit_Code
                then O.Code
                else Journal.Exit_Code'Last),
             False_Hit => O.False_Hit,
             Stored    => O.Stored,
             Took      => Took,
             Looked    => Looked),
            Name),
         Compiled => True);
      if O.Reason /= "" then
         Files.Replace
           (Stores.Place (S, "reasons", Name), To_String (O.Reason), Unused);
      else
         Unused := Posix.Unlink (Stores.Place (S, "reasons", Name));
      end if;
   end Note;

   -----------------------
   -- Compile_And_Judge --
   -----------------------

   --  Compiles, compares with the hit if there was one, and stores.
   procedure Compile_And_Judge
     (S    : Stores.Store;
      R    : Request;
      A    : Asks.Ask;
      C    : Compilers.Compiler;
      From : Compile_Stores.Stored;
      O    : in out Ended)
   is
      Root   : constant String := To_String (R.Root);
      Work   : constant String := Stores.New_Work (S);
      Start  : constant Files.Status := Files.Look (Work);
      M      : Made;
      Silent : Boolean;
      Key    : Digest_Text;
      Times  : Word_List;
      Same   : Boolean;
      Ok     : Boolean;
   begin
      if Work = "" then
         O.Judged := Verdicts.Run_No_Sandbox;
         return;
      end if;
      Compile (R, A, Work, O.Code, Silent);
      Stores.End_Work (S);
      if O.Code = Processes.Not_Started then
         O :=
           (Judged => Verdicts.Run_Unread,
            Reason => +"the compiler cannot be started",
            others => <>);
         return;
      end if;
      if O.Code = 0 then
         Take (R, A, Start, M);
      else
         M.Problem := +"it does not compile";
      end if;
      Same :=
        Asks.Read (Root, To_String (R.Working_Dir), R.Command, C).Key = A.Key;
      if Verdicts.Is_Hit (O.Judged) then
         --  Only when what it was made from is still there to compare.
         Compile_Stores.Make_Key (A, From.Sources, Key, Times, Ok);
         O.False_Hit :=
           Same
           and then Ok
           and then Key = From.Key
           and then (O.Code /= 0
                     or else (M.Ok
                              and then not (Silent
                                            and then M.Key = From.Key
                                            and then M.Ali = From.Ali
                                            and then M.Object.all
                                                     = From.Object.all)));
      end if;
      if O.False_Hit then
         Compile_Stores.Forget (S, From.Key);
         Stores.Stop
           (S, Stopped_Name, To_String (A.Unit) & " came out different", Ok);
         O.Reason := +"its stored compile was false";
      elsif Verdicts.May_Store
              (O.Judged,
               (Exit_Code   => O.Code,
                Inputs_Same => Same and then M.Ok,
                Output_Kept => Silent))
      then
         Compile_Stores.Keep
           (S, A, M.Key, M.Sources, To_String (M.Ali), M.Object.all, O.Stored);
      else
         O.Reason :=
           (if M.Problem /= ""
            then M.Problem
            elsif not Silent
            then +"the compiler said something"
            else +"where sources are changed as it was compiled");
      end if;
      Files.Free (M.Object);
   end Compile_And_Judge;

   ---------
   -- Run --
   ---------

   procedure Run
     (S       : Stores.Store;
      Mode    : Settings.Run_Mode;
      Recheck : Boolean;
      R       : Request;
      O       : out Ended)
   is
      Root   : constant String := To_String (R.Root);
      Start  : constant Numbers.Count := Clocks.Milliseconds;
      Looked : Numbers.Count := 0;
      C      : Compilers.Compiler;
      A      : Asks.Ask;
      From   : Compile_Stores.Stored;
      Facts  : Verdicts.Facts :=
        (Mode          => Mode,
         Settings_Read => True,
         Sandboxed     => Stores.Is_Open (S),
         Stopped       => Stores.Is_Stopped (S, Stopped_Name),
         Recheck_Due   => Recheck,
         others        => False);
      Ok     : Boolean;
   begin
      O := (others => <>);
      if Mode /= Settings.Off
        and then Facts.Sandboxed
        and then not Facts.Stopped
      then
         Compilers.Find (S, R.Command.First_Element, C);
         A :=
           (if C.Ok
            then Asks.Read (Root, To_String (R.Working_Dir), R.Command, C)
            else (Problem => C.Problem, others => <>));
         if A.Ok then
            From := Compile_Stores.Find (S, A);
         end if;
         O.Reason := A.Problem;
      end if;
      Facts.Inputs_Read := A.Ok or else Facts.Stopped;
      Facts.Found := From.Found;
      Facts.Intact := From.Intact;
      Facts.Keys_Equal := From.Keys_Equal;
      O.Judged := Verdicts.Judge (Facts);
      if O.Judged = Verdicts.Serve then
         Serve (R, A, From, Ok);
         if not Ok then
            O.Judged := Verdicts.Run_Damaged;
         end if;
      end if;
      Looked := Clocks.Milliseconds - Start;
      if not Is_Plain (O) and then O.Judged /= Verdicts.Serve then
         Compile_And_Judge (S, R, A, C, From, O);
      end if;
      if Mode /= Settings.Off and then Stores.Is_Open (S) then
         Note (S, A, R, O, Clocks.Milliseconds - Start - Looked, Looked);
      end if;
      Files.Free (From.Object);
   end Run;

   procedure Trim (S : Stores.Store) is
   begin
      Stores.Trim (S, Most_Objects, "compiles");
      Stores.Trim (S, Most_Lists, "lists");
   end Trim;

end Adacache.Shell.Compiles;
