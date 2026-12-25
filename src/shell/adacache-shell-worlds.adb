with Ada.Environment_Variables;
with GNAT.OS_Lib;

with Adacache.Entries;
with Adacache.Shell.Boxes;
with Adacache.Shell.Clocks;
with Adacache.Shell.Files;
with Adacache.Shell.Posix;
with Adacache.Shell.Processes;

package body Adacache.Shell.Worlds is

   package Environment renames Ada.Environment_Variables;

   --  The most the entries may take together.
   Store_Limit : constant := 2**30;

   --  A folder a command writes in is as one it would make for itself.
   Plain_Folder : constant := 8#755#;

   --  What a shell exits with when a command cannot be started.
   Cannot_Start : constant := 127;

   ----------------
   -- Store_Root --
   ----------------

   --  Where the XDG rules put it; "" when they put it nowhere.
   function Store_Root return String is
      Cache : constant String := Environment.Value ("XDG_CACHE_HOME", "");
      Home  : constant String := Environment.Value ("HOME", "");
   begin
      return
        (if Cache /= "" and then Cache (Cache'First) = '/'
         then Cache & "/adacache"
         elsif Home /= "" and then Home (Home'First) = '/'
         then Home & "/.cache/adacache"
         else "");
   end Store_Root;

   function Here return Real is
      Ok : Boolean;
   begin
      return W : Real do
         Stores.Open (W.Store, Store_Root, Ok);
      end return;
   end Here;

   function Store_Of (W : Real) return Stores.Store
   is (W.Store);

   overriding
   function Now (W : Real) return Ages.Moment
   is (Clocks.Now);

   overriding
   function Zone (W : Real; At_Moment : Ages.Moment) return Ages.Offset
   is (Clocks.Zone (At_Moment));

   overriding
   function Milliseconds (W : Real) return Numbers.Count
   is (Clocks.Milliseconds);

   --------------
   -- Is_Drawn --
   --------------

   overriding
   function Is_Drawn (W : Real; One_In : Positive) return Boolean is
      Bytes : constant String := Files.Part_Of ("/dev/urandom", 0, 4);
      Drawn : Long_Long_Integer := 0;
   begin
      for B of Bytes loop
         Drawn := Drawn * 2**8 + Character'Pos (B);
      end loop;
      --  With no chance to be had, every hit is run.
      return Bytes'Length < 4 or else Drawn mod Long_Long_Integer (One_In) = 0;
   end Is_Drawn;

   --  A run in the box needs both: its work is under the store.
   overriding
   function Sandbox_Works (W : Real) return Boolean
   is (Stores.Is_Open (W.Store) and then Boxes.Works);

   overriding
   function Is_Stopped (W : Real; Name : String) return Boolean
   is (Stores.Is_Stopped (W.Store, Name));

   overriding
   function Find (W : Real; Key : Digest_Text) return Stores.Stored
   is (Stores.Find (W.Store, Key));

   overriding
   procedure Gather
     (W : in out Real; R : Inputs.Request; G : out Inputs.Gathered)
   is
      pragma Unreferenced (W);
   begin
      G := Inputs.Gather (R);
   end Gather;

   ---------------
   -- Take_Text --
   ---------------

   procedure Take_Text (Path : String; Into : out Text; Ok : in out Boolean) is
      Whole : Files.Text_Access;
      Read  : Boolean;
   begin
      Into := +"";
      Files.Read_Whole (Path, Entries.Max_Output, Whole, Read);
      if Read then
         Into := +Whole.all;
         Files.Free (Whole);
      end if;
      Ok := Ok and then Read;
   end Take_Text;

   ---------------
   -- Run_Boxed --
   ---------------

   overriding
   procedure Run_Boxed (W : in out Real; G : Inputs.Gathered; R : out Runs.Ran)
   is
      Work  : constant String := Stores.New_Work (W.Store);
      Box   : Boxes.Box := G.Box;
      Words : Word_List := ["bwrap"];
      Start : constant Numbers.Count := Clocks.Milliseconds;
      Made  : Boolean := Work /= "";
   begin
      R := (Code => Processes.Not_Started, others => <>);
      for Place of G.Writes loop
         declare
            Path : constant String :=
              Work
              & "/w"
              & Numbers.Image (Numbers.Count (Box.Writable.Length));
         begin
            Made := Made and then Posix.Make_Folder (Path, Plain_Folder);
            Box.Writable.Append (Boxes.Bind'(+Path, +Place));
         end;
      end loop;
      if not Made then
         W.Say ("a folder to work in cannot be made");
         Stores.End_Work (W.Store);
         return;
      end if;
      Words.Append_Vector (Boxes.Arguments (Box));
      R.Code :=
        Processes.Run
          (Boxes.Program, Words, [], Work & "/out", Work & "/err", True);
      if R.Code = Processes.Not_Started then
         Stores.End_Work (W.Store);
         return;
      end if;
      R.Took := Clocks.Milliseconds - Start;
      R.Output_Kept := True;
      Take_Text (Work & "/out", R.Output, R.Output_Kept);
      Take_Text (Work & "/err", R.Errors, R.Output_Kept);
      Stores.End_Work (W.Store);
   end Run_Boxed;

   -----------------
   -- Run_Plainly --
   -----------------

   overriding
   procedure Run_Plainly
     (W : in out Real; R : Inputs.Request; Code : out Integer) is
   begin
      Posix.Become (R.Command);
      W.Say (R.Command.First_Element & " cannot be run");
      Code := Cannot_Start;
   end Run_Plainly;

   ----------
   -- Keep --
   ----------

   overriding
   procedure Keep (W : in out Real; Pass : Stores.Kept; Ok : out Boolean) is
   begin
      Stores.Keep (W.Store, Pass, Ok);
      Stores.Trim (W.Store, Store_Limit);
   end Keep;

   overriding
   procedure Forget (W : in out Real; Key : Digest_Text) is
   begin
      Stores.Forget (W.Store, Key);
   end Forget;

   overriding
   procedure Stop (W : in out Real; Name, Reason : String) is
      Ok : Boolean;
   begin
      Stores.Stop (W.Store, Name, Reason, Ok);
      if not Ok then
         W.Say (Name & " could not be marked as stopped");
      end if;
   end Stop;

   ----------
   -- Note --
   ----------

   overriding
   procedure Note
     (W    : in out Real;
      What : Journal.Event;
      Name : String;
      G    : Inputs.Gathered) is
   begin
      Stores.Note (W.Store, Journal.Image (What, Name));
      Stores.Keep_Inputs (W.Store, Name, G.Items);
   end Note;

   ---------
   -- Say --
   ---------

   overriding
   procedure Say (W : in out Real; Line : String) is
      pragma Unreferenced (W);
      Whole  : constant String := "adacache: " & Line & ASCII.LF;
      Unused : Integer;
   begin
      Unused :=
        GNAT.OS_Lib.Write (GNAT.OS_Lib.Standerr, Whole'Address, Whole'Length);
   end Say;

end Adacache.Shell.Worlds;
