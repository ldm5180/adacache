with Ada.Command_Line;
with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Text_IO;
with GNAT.OS_Lib;

with Adacache.Settings;
with Adacache.Shell.Compiles;
with Adacache.Shell.Configs;
with Adacache.Shell.Options;
with Adacache.Shell.Posix;
with Adacache.Shell.Reports;
with Adacache.Shell.Roots;
with Adacache.Shell.Runs;
with Adacache.Shell.Stores;
with Adacache.Shell.Worlds;

with Adacache_Config;

procedure Adacache.Main is

   use Adacache.Shell;
   use type Settings.Run_Mode;

   --  A command line that is wrong, as other tools have it.
   Usage : constant := 2;

   --  What a shell exits with when a command cannot be started.
   Cannot_Start : constant := 127;

   function Words return Word_List is
   begin
      return Result : Word_List do
         for I in 1 .. Ada.Command_Line.Argument_Count loop
            Result.Append (Ada.Command_Line.Argument (I));
         end loop;
      end return;
   end Words;

   function Variable (Name : String) return Text
   is (+Ada.Environment_Variables.Value (Name, ""));

   function Run_It (P : Options.Parsed) return Integer is
      World : Worlds.Real := Worlds.Here;
   begin
      return
        Runs.Run
          (World,
           P.Request,
           (Mode             => Variable ("ADACACHE"),
            Expire_Option    => P.Expire,
            Expire_Variable  => Variable ("ADACACHE_EXPIRE"),
            Recheck_Option   => P.Recheck,
            Recheck_Variable => Variable ("ADACACHE_RECHECK")));
   end Run_It;

   --  This process becomes the compiler, its environment and streams as they
   --  are.
   function Compile_Plainly (P : Options.Parsed) return Integer is
   begin
      Posix.Become (P.Request.Command);
      Ada.Text_IO.Put_Line
        (Ada.Text_IO.Standard_Error,
         "adacache: " & P.Request.Command.First_Element & " cannot be run");
      return Cannot_Start;
   end Compile_Plainly;

   function Compile_It (P : Options.Parsed) return Integer is
      Asked_Rate : constant String :=
        To_String (Variable ("ADACACHE_RECHECK"));
      Mode       : Settings.Run_Mode;
      Rate       : Settings.Recheck_Rate := Settings.Compile_Recheck;
      Unused     : Boolean;
      Result     : Compiles.Ended;
   begin
      Settings.Read_Mode (To_String (Variable ("ADACACHE")), Mode, Unused);
      if Mode = Settings.Off
        or else not Roots.Is_Within
                      (To_String (P.Request.Working_Dir), To_String (P.Only))
      then
         return Compile_Plainly (P);
      elsif Asked_Rate /= "" then
         Settings.Read_Recheck (Asked_Rate, Rate, Unused);
      end if;
      declare
         World : Worlds.Real := Worlds.Here;
         Store : constant Stores.Store := Worlds.Store_Of (World);
      begin
         Compiles.Run
           (Store,
            Mode,
            World.Is_Drawn (Rate),
            (P.Root, P.Request.Working_Dir, P.Request.Command),
            Result);
         if Result.False_Hit then
            World.Say
              (P.Request.Command.Last_Element
               & " did not come out as it was stored; no compile is served"
               & " until adacache clear compiles");
         end if;
         if Result.Stored and then World.Is_Drawn (Compiles.Trim_Rate) then
            Compiles.Trim (Store);
         end if;
      end;
      return
        (if Compiles.Is_Plain (Result)
         then Compile_Plainly (P)
         else Result.Code);
   end Compile_It;

   function Configure (P : Options.Parsed) return Integer is
      Problem : Text;
   begin
      Configs.Write
        (To_String (P.Root),
         To_String (P.Only),
         To_String (P.Output),
         P.Request.Command,
         Problem);
      if Problem = "" then
         return 0;
      end if;
      Ada.Text_IO.Put_Line
        (Ada.Text_IO.Standard_Error, "adacache: " & To_String (Problem));
      return 1;
   end Configure;

   --  Stats, why and clear, which need the store.
   function Tend (P : Options.Parsed) return Integer is
      Store : constant Stores.Store := Worlds.Store_Of (Worlds.Here);
      Name  : constant String := To_String (P.Request.Name);
      Ok    : Boolean := True;
   begin
      if not Stores.Is_Open (Store) then
         Ada.Text_IO.Put_Line ("adacache: the store cannot be opened");
         return 1;
      end if;
      case P.Action is
         when Options.Stats =>
            Ada.Text_IO.Put (Reports.Stats (Store, Name));

         when Options.Why   =>
            Ada.Text_IO.Put (Reports.Why (Store, Name));

         when others        =>
            if Name = "" then
               Stores.Clear_All (Store, Ok);
               Ada.Text_IO.Put_Line
                 (if Ok then "cleared" else "not every entry can be removed");
            else
               Stores.Lift (Store, Name, Ok);
               Ada.Text_IO.Put_Line
                 (Name & (if Ok then " may go on" else " is not stopped"));
            end if;
      end case;
      return (if Ok then 0 else 1);
   end Tend;

   P    : constant Options.Parsed :=
     Options.Parse (Words, Ada.Directories.Current_Directory);
   Code : Integer := 0;

begin
   case P.Action is
      when Options.Run                                 =>
         Code := Run_It (P);

      when Options.Compile                             =>
         Code := Compile_It (P);

      when Options.Config                              =>
         Code := Configure (P);

      when Options.Stats | Options.Why | Options.Clear =>
         Code := Tend (P);

      when Options.Help                                =>
         Ada.Text_IO.Put (Options.Help_Text);

      when Options.Version                             =>
         Ada.Text_IO.Put_Line ("adacache " & Adacache_Config.Crate_Version);

      when Options.Wrong                               =>
         Ada.Text_IO.Put_Line
           (Ada.Text_IO.Standard_Error, "adacache: " & To_String (P.Problem));
         Code := Usage;
   end case;
   Ada.Text_IO.Flush;
   GNAT.OS_Lib.OS_Exit (Code);
end Adacache.Main;
