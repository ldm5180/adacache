with Adacache.Shell.Files;

package body Adacache.Shell.Options is

   New_Line : constant Character := ASCII.LF;

   ---------------
   -- Help_Text --
   ---------------

   function Help_Text return String
   is ("adacache: remember a test's pass, and only when it is safe to"
       & New_Line
       & New_Line
       & "  adacache run --name NAME [OPTION...] -- COMMAND [ARGUMENT...]"
       & New_Line
       & "    --read PATH     a file or folder the command may read"
       & New_Line
       & "    --write FOLDER  an empty folder to write in, then discarded"
       & New_Line
       & "    --tool PROGRAM  a program it may run, with its libraries"
       & New_Line
       & "    --env VARIABLE  a variable it may see"
       & New_Line
       & "    --proc          its own processes in /proc, no more"
       & New_Line
       & "    --expire WHEN   a pass's life: midnight, 45s, 90m, 8h, 7d"
       & New_Line
       & "    --recheck N     one hit in N is run anyway"
       & New_Line
       & "  adacache config [--root FOLDER] [--only FOLDER] --output FILE"
       & New_Line
       & "                  [-- WORD...]"
       & New_Line
       & "    write a configuration that has gprbuild cache its Ada compiles;"
       & New_Line
       & "    --root is what differs between checkouts that are to share them,"
       & New_Line
       & "    --only the folder of the objects to cache, if not every one,"
       & New_Line
       & "    each WORD is one for gprconfig, such as --config=c"
       & New_Line
       & "  adacache compile [--root FOLDER] [--only FOLDER] -- COMPILER"
       & New_Line
       & "                   WORD..."
       & New_Line
       & "    one compile, as that configuration has gprbuild ask for it"
       & New_Line
       & "  adacache stats [NAME]  what serving hits would have saved"
       & New_Line
       & "  adacache why NAME      which input made its last run a new one"
       & New_Line
       & "  adacache clear [NAME]  drop all entries, or let NAME go on"
       & New_Line
       & "  adacache version"
       & New_Line
       & New_Line
       & "ADACACHE is off, watch (the default) or on.  ADACACHE_EXPIRE and"
       & New_Line
       & "ADACACHE_RECHECK are as the options; of the two the stricter holds."
       & New_Line);

   function Refused (Problem : String) return Parsed
   is ((Action => Wrong, Problem => +Problem, others => <>));

   -----------------
   -- Take_Option --
   -----------------

   --  One option and its value, into P.  A second of what may be given once
   --  is wrong.
   procedure Take_Option (P : in out Parsed; Option, Value : String) is

      procedure Once (Place : in out Text) is
      begin
         if Place = "" then
            Place := +Value;
         else
            P := Refused (Option & " is given twice");
         end if;
      end Once;

   begin
      if Option = "" or else Option (Option'First) /= '-' then
         P :=
           Refused ("'" & Option & "' is no option; -- goes before a command");
      elsif Value = "" then
         P := Refused (Option & " needs a value");
      elsif Option = "--name" then
         Once (P.Request.Name);
      elsif Option = "--read" then
         P.Request.Reads.Append (Value);
      elsif Option = "--write" then
         P.Request.Writes.Append (Value);
      elsif Option = "--tool" then
         P.Request.Tools.Append (Value);
      elsif Option = "--env" then
         P.Request.Variables.Append (Value);
      elsif Option = "--expire" then
         Once (P.Expire);
      elsif Option = "--recheck" then
         Once (P.Recheck);
      elsif Option = "--save" then
         P := Refused ("--save is not made yet (PLAN.md, stage 5)");
      else
         P := Refused ("no such option: '" & Option & "'");
      end if;
   end Take_Option;

   --------------
   -- Take_Run --
   --------------

   function Take_Run (Words : Word_List; Working_Dir : String) return Parsed is
      P : Parsed := (Action => Run, others => <>);
      I : Positive := 2;
      N : constant Natural := Natural (Words.Length);
   begin
      P.Request.Working_Dir := +Working_Dir;
      while I <= N and then Words (I) /= "--" loop
         if Words (I) = "--proc" then
            P.Request.Own_Proc := True;
            I := I + 1;
         else
            Take_Option (P, Words (I), (if I < N then Words (I + 1) else ""));
            I := I + 2;
         end if;
         if P.Action = Wrong then
            return P;
         end if;
      end loop;
      if P.Request.Name = "" then
         return Refused ("run needs --name");
      elsif not Names.Is_Name (To_String (P.Request.Name)) then
         return Refused ("no name: '" & To_String (P.Request.Name) & "'");
      elsif I >= N then
         return Refused ("run needs -- and then a command");
      end if;
      for J in I + 1 .. N loop
         P.Request.Command.Append (Words (J));
      end loop;
      return P;
   end Take_Run;

   ----------------
   -- Take_Paths --
   ----------------

   --  --root, --only, --output where it is wanted, and a command after --.
   function Take_Paths
     (Action : Action_Kind; Words : Word_List; Working_Dir : String)
      return Parsed
   is
      P : Parsed := (Action => Action, others => <>);
      I : Positive := 2;
      N : constant Natural := Natural (Words.Length);

      procedure Once (Place : in out Text) is
      begin
         if I = N then
            P := Refused (Words (I) & " needs a value");
         elsif Place /= "" then
            P := Refused (Words (I) & " is given twice");
         else
            Place := +Files.Absolute (Words (I + 1), Working_Dir);
         end if;
      end Once;

   begin
      P.Request.Working_Dir := +Working_Dir;
      while I <= N and then Words (I) /= "--" loop
         if Words (I) = "--root" then
            Once (P.Root);
         elsif Words (I) = "--only" then
            Once (P.Only);
         elsif Words (I) = "--output" and then Action = Config then
            Once (P.Output);
         else
            P := Refused ("no such option: '" & Words (I) & "'");
         end if;
         if P.Action = Wrong then
            return P;
         end if;
         I := I + 2;
      end loop;
      for J in I + 1 .. N loop
         P.Request.Command.Append (Words (J));
      end loop;
      if Action = Config and then P.Output = "" then
         return Refused ("config needs --output");
      elsif Action = Compile and then P.Request.Command.Is_Empty then
         return Refused ("compile needs -- and then a compiler");
      end if;
      return P;
   end Take_Paths;

   ---------------
   -- Take_Name --
   ---------------

   --  An action with at most one name after it.
   function Take_Name
     (Action : Action_Kind; Words : Word_List; Needed : Boolean) return Parsed
   is
      P : Parsed := (Action => Action, others => <>);
   begin
      if Natural (Words.Length) > 2 then
         return Refused ("one too many: '" & Words (3) & "'");
      elsif Natural (Words.Length) = 2 then
         P.Request.Name := +Words (2);
         if not Names.Is_Name (Words (2)) then
            return Refused ("no name: '" & Words (2) & "'");
         end if;
      elsif Needed then
         return Refused (Words (1) & " needs a name");
      end if;
      return P;
   end Take_Name;

   -----------
   -- Parse --
   -----------

   function Parse (Words : Word_List; Working_Dir : String) return Parsed is
   begin
      if Words.Is_Empty then
         return Refused ("nothing to do; see adacache help");
      end if;
      declare
         Verb : constant String := Words (1);
      begin
         return
           (if Verb = "run"
            then Take_Run (Words, Working_Dir)
            elsif Verb = "compile"
            then Take_Paths (Compile, Words, Working_Dir)
            elsif Verb = "config"
            then Take_Paths (Config, Words, Working_Dir)
            elsif Verb = "stats"
            then Take_Name (Stats, Words, Needed => False)
            elsif Verb = "why"
            then Take_Name (Why, Words, Needed => True)
            elsif Verb = "clear"
            then Take_Name (Clear, Words, Needed => False)
            elsif Verb in "help" | "--help" | "-h"
            then (Action => Help, others => <>)
            elsif Verb in "version" | "--version"
            then (Action => Version, others => <>)
            else Refused ("no such action: '" & Verb & "'"));
      end;
   end Parse;

end Adacache.Shell.Options;
