with Ada.Command_Line;
with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Text_IO;
with GNAT.OS_Lib;

with Adacache.Shell.Options;
with Adacache.Shell.Reports;
with Adacache.Shell.Runs;
with Adacache.Shell.Stores;
with Adacache.Shell.Worlds;

with Adacache_Config;

procedure Adacache.Main is

   use Adacache.Shell;

   --  A command line that is wrong, as other tools have it.
   Usage : constant := 2;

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
