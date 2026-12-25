with Ada.Environment_Variables;
with Ada.Strings.Unbounded;
with GNAT.OS_Lib;

with Adacache.Config_Lines;
with Adacache.Shell.Files;
with Adacache.Shell.Posix;
with Adacache.Shell.Processes;

package body Adacache.Shell.Configs is

   use type Config_Lines.Line_Kind;
   use type GNAT.OS_Lib.String_Access;

   package Unbounded renames Ada.Strings.Unbounded;

   LF : constant Character := ASCII.LF;

   Max_Config : constant := 2**22;

   ---------------
   -- Gprconfig --
   ---------------

   --  Has gprconfig write to Path.
   procedure Gprconfig (Path : String; Words : Word_List; Problem : out Text)
   is
      Program   : GNAT.OS_Lib.String_Access :=
        GNAT.OS_Lib.Locate_Exec_On_Path ("gprconfig");
      Arguments : Word_List := ["gprconfig", "--batch", "-o", Path];
      Variables : Word_List;

      procedure Take (Name, Value : String) is
      begin
         Variables.Append (Name & "=" & Value);
      end Take;

   begin
      Problem := +"";
      if Program = null then
         Problem := +"gprconfig is not on PATH";
         return;
      end if;
      Ada.Environment_Variables.Iterate (Take'Access);
      Arguments.Append ("--config=ada");
      Arguments.Append_Vector (Words);
      if Processes.Run
           (Program.all,
            Arguments,
            Variables,
            Path & ".out",
            Path & ".err",
            Echo => False)
        /= 0
      then
         Processes.Show ("/dev/null", Path & ".err");
         Problem := +"gprconfig finds no such compiler";
      end if;
      GNAT.OS_Lib.Free (Program);
   end Gprconfig;

   ----------
   -- Edit --
   ----------

   --  The text with every line that says how Ada is compiled changed.
   procedure Edit
     (Source, Root, Only : String; Result : out Text; Problem : out Text)
   is
      Tool     : constant String := Files.Resolved ("/proc/self/exe");
      Compiler : Text;
      First    : Positive := Source'First;
      Switches : Natural := 0;
      Of_Ada   : Boolean := False;  --  in the package that compiles

      function Quoted (Word : String) return String
      is ("""" & Word & """");

      --  An option and its folder, when there is one.
      function Given (Option, Folder : String) return String
      is (if Folder = ""
          then ""
          else ", " & Quoted (Option) & ", " & Quoted (Folder));

      --  The words before the compiler's own.
      function Leading return String
      is ("("
          & Quoted ("compile")
          & Given ("--root", Root)
          & Given ("--only", Only)
          & ", "
          & Quoted ("--")
          & ", "
          & Quoted (To_String (Compiler))
          & ") & ");

      procedure Take (Line : String) is
         Read  : constant Config_Lines.Line_Found := Config_Lines.Read (Line);
         Found : constant Config_Lines.Line_Found :=
           (if not Of_Ada
              and then Read.Kind
                       in Config_Lines.Ada_Driver
                        | Config_Lines.Ada_Switches
                        | Config_Lines.Strange
            then (Kind => Config_Lines.Other, others => <>)
            else Read);

         function Changed (To : String) return String
         is (Line (Line'First .. Found.First - 1)
             & To
             & Line (Found.Last + 1 .. Line'Last));
      begin
         case Found.Kind is
            when Config_Lines.Ada_Driver                                    =>
               if Compiler /= "" then
                  Problem := +"gprconfig names two Ada compilers";
               end if;
               Compiler := +Line (Found.First .. Found.Last);
               Unbounded.Append (Result, Changed (Tool));

            when Config_Lines.Ada_Switches                                  =>
               Unbounded.Append (Result, Line & " " & Leading);
               Switches := Switches + 1;

            when Config_Lines.Borrowed_Driver                               =>
               Unbounded.Append
                 (Result, Changed (Quoted (To_String (Compiler))));

            when Config_Lines.Compiler_Package | Config_Lines.Other_Package =>
               Of_Ada := Found.Kind = Config_Lines.Compiler_Package;
               Unbounded.Append (Result, Line);

            when Config_Lines.Other                                         =>
               Unbounded.Append (Result, Line);

            when Config_Lines.Strange                                       =>
               Problem := +("gprconfig's line does not read:" & Line);
         end case;
         if Compiler = ""
           and then Found.Kind
                    in Config_Lines.Ada_Switches | Config_Lines.Borrowed_Driver
         then
            Problem := +"gprconfig names the Ada compiler too late";
         end if;
         Unbounded.Append (Result, LF);
      end Take;

   begin
      Result := +"";
      Problem := +"";
      for I in Source'Range loop
         if Source (I) = LF then
            declare
               Line : constant String (1 .. I - First) :=
                 Source (First .. I - 1);
            begin
               if Line'Length > Config_Lines.Max_Line then
                  Problem := +"gprconfig wrote a line that is too long";
                  return;
               end if;
               Take (Line);
            end;
            First := I + 1;
         end if;
      end loop;
      if Problem = "" and then (Compiler = "" or else Switches /= 1) then
         Problem := +"gprconfig does not say how Ada is compiled";
      end if;
   end Edit;

   --  A path the compiler and a project file both take as it is.
   function Is_Sound (Folder : String) return Boolean
   is (Folder /= "/"
       and then (for all C of Folder =>
                   C not in '"' | '=' | ASCII.NUL .. ' '));

   -----------
   -- Write --
   -----------

   procedure Write
     (Root, Only, Output : String; Words : Word_List; Problem : out Text)
   is
      Beside : constant String := Output & ".new";
      Whole  : Files.Text_Access;
      Result : Text;
      Ok     : Boolean;
      Unused : Boolean;
   begin
      if not Is_Sound (Root) then
         Problem := +("this cannot be a root: '" & Root & "'");
         return;
      elsif not Is_Sound (Only) then
         Problem := +("this cannot be the only folder: '" & Only & "'");
         return;
      end if;
      Gprconfig (Beside, Words, Problem);
      if Problem = "" then
         Files.Read_Whole (Beside, Max_Config, Whole, Ok);
         if Ok then
            Edit (Whole.all, Root, Only, Result, Problem);
            Files.Free (Whole);
         else
            Problem := +"gprconfig wrote nothing";
         end if;
      end if;
      for Extension of Word_List'["", ".out", ".err"] loop
         Unused := Posix.Unlink (Beside & Extension);
      end loop;
      if Problem = "" then
         Files.Replace (Output, To_String (Result), Ok, Files.Shared_File);
         if not Ok then
            Problem := +(Output & " cannot be written");
         end if;
      end if;
   end Write;

end Adacache.Shell.Configs;
