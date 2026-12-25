with Ada.Containers.Indefinite_Ordered_Sets;
with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Strings.Unbounded;
with GNAT.OS_Lib;
with GNAT.SHA256;

with Adacache.Names;
with Adacache.Records;
with Adacache.Shell.Files;
with Adacache.Shell.Libraries;
with Adacache.Shell.Processes;

package body Adacache.Shell.Compilers is

   use type Files.File_Kind;
   use type GNAT.OS_Lib.String_Access;

   package Unbounded renames Ada.Strings.Unbounded;

   LF : constant Character := ASCII.LF;

   --  More than what is kept of any compiler.
   Max_Kept : constant := 2**20;

   package Path_Sets is new Ada.Containers.Indefinite_Ordered_Sets (String);

   type Parts is record
      Programs : Path_Sets.Set;  --  hashed
      Folders  : Path_Sets.Set;  --  looked at only
      Problem  : Text;
      Runtime  : Text;
   end record;

   function Folder_Of (Path : String) return String
   renames Ada.Directories.Containing_Directory;

   function Environment return Word_List is
      Name : constant String := "PATH";
   begin
      return [Name & "=" & Ada.Environment_Variables.Value (Name, "")];
   end Environment;

   ------------
   -- Answer --
   ------------

   --  The driver's one line for a question, "" for none.
   function Answer (Driver, Question : String) return String is
      Said : Text;
      Ok   : Boolean;
   begin
      Processes.Ask (Driver, [Driver, Question], Environment, Said, Ok);
      declare
         Line : constant String := To_String (Said);
      begin
         return
           (if Ok
              and then Line'Length > 1
              and then Line (Line'Last) = LF
              and then (for all C of Line (Line'First .. Line'Last - 1) =>
                          C /= LF)
            then Line (Line'First .. Line'Last - 1)
            else "");
      end;
   end Answer;

   ----------------
   -- Program_At --
   ----------------

   --  The driver's name for a program it runs: a path, or a word that it
   --  finds on PATH.
   function Program_At (Name : String) return String is
      Found : GNAT.OS_Lib.String_Access;
   begin
      if Name = "" then
         return "";
      elsif Name (Name'First) = '/' then
         return Files.Resolved (Name);
      end if;
      Found := GNAT.OS_Lib.Locate_Exec_On_Path (Name);
      if Found = null then
         return "";
      end if;
      return Path : constant String := Files.Resolved (Found.all) do
         GNAT.OS_Lib.Free (Found);
      end return;
   end Program_At;

   -----------------
   -- Add_Program --
   -----------------

   procedure Add_Program (P : in out Parts; Name, Path : String) is
      Needed  : Word_List;
      Problem : Text;
   begin
      if P.Problem /= "" then
         return;
      elsif Path = "" or else Files.Look (Path).Kind /= Files.Ordinary then
         P.Problem := +("the compiler's " & Name & " cannot be found");
         return;
      end if;
      P.Programs.Include (Path);
      P.Folders.Include (Folder_Of (Path));
      Libraries.List (Path, Environment, Needed, Problem);
      P.Problem := Problem;
      for Library of Needed loop
         P.Programs.Include (Files.Resolved (Library));
      end loop;
   end Add_Program;

   --------------
   -- Parts_Of --
   --------------

   function Parts_Of (Driver : String) return Parts is
      P       : Parts;
      Library : constant String := Answer (Driver, "-print-libgcc-file-name");
      Specs   : constant String := Answer (Driver, "-print-file-name=specs");
   begin
      Add_Program (P, "driver", Files.Resolved (Driver));
      Add_Program
        (P, "gnat1", Program_At (Answer (Driver, "-print-prog-name=gnat1")));
      Add_Program
        (P, "as", Program_At (Answer (Driver, "-print-prog-name=as")));
      if Library = "" or else Library (Library'First) /= '/' then
         P.Problem := +"the compiler does not say where its library is";
         return P;
      end if;
      declare
         Home : constant String := Files.Resolved (Folder_Of (Library));
      begin
         P.Runtime := +(Home & "/adainclude");
         P.Folders.Include (Home);
         P.Folders.Include (Files.Resolved (To_String (P.Runtime)));
      end;
      if Files.Look (Files.Resolved (To_String (P.Runtime))).Kind
        /= Files.Folder
      then
         P.Problem := +"the compiler's own sources cannot be found";
      elsif Specs /= "" and then Specs (Specs'First) = '/' then
         P.Programs.Include (Files.Resolved (Specs));
      end if;
      return P;
   end Parts_Of;

   ----------
   -- Make --
   ----------

   --  The compiler, hashed, and what to keep of it: the digest, the runtime's
   --  folder, and a stamp and a path for each file and folder.
   procedure Make (Driver : String; Found : out Compiler; Kept : out Text) is
      P    : constant Parts := Parts_Of (Driver);
      Hash : GNAT.SHA256.Context;
      Hex  : Digest_Text;
      Ok   : Boolean := P.Problem = "";

      procedure Keep (Path : String) is
      begin
         Unbounded.Append
           (Kept, Files.Stamp (Files.Look (Path)) & " " & Path & LF);
      end Keep;

   begin
      Found := (Problem => P.Problem, Runtime => P.Runtime, others => <>);
      Kept := +"";
      --  The stamps first: a change while hashing then shows in them.
      for Path of P.Programs loop
         Keep (Path);
      end loop;
      for Path of P.Folders loop
         Keep (Path);
      end loop;
      for Path of P.Programs loop
         exit when not Ok;
         Files.Digest (Path, Hex, Ok);
         GNAT.SHA256.Update (Hash, Records.Image (Records.File, Path));
         GNAT.SHA256.Update (Hash, Records.Image (Records.Content, Hex));
         if not Ok then
            Found.Problem := +(Path & " cannot be read");
         end if;
      end loop;
      Found.Ok := Ok;
      Found.Digest := GNAT.SHA256.Digest (Hash);
      Unbounded.Insert
        (Kept, 1, Found.Digest & LF & To_String (Found.Runtime) & LF);
   end Make;

   -------------
   -- Recall --
   -------------

   --  What was kept, when every file in it is as it was.
   procedure Recall (Path : String; Found : out Compiler) is
      Whole       : Files.Text_Access;
      Ok          : Boolean;
      First, Last : Natural;
      Number      : Natural := 0;

      procedure Take (Line : String) is
         Slash : Natural := Line'First;
      begin
         if Number = 1 then
            Ok := Names.Is_Digest (Line);
            if Ok then
               Found.Digest := Line;
            end if;
         elsif Number = 2 then
            Found.Runtime := +Line;
         else
            while Slash <= Line'Last and then Line (Slash) /= '/' loop
               Slash := Slash + 1;
            end loop;
            Ok :=
              Slash <= Line'Last
              and then Files.Stamp (Files.Look (Line (Slash .. Line'Last)))
                       & " "
                       & Line (Slash .. Line'Last)
                       = Line;
         end if;
      end Take;

   begin
      Found := (others => <>);
      Files.Read_Whole (Path, Max_Kept, Whole, Ok);
      if not Ok then
         return;
      end if;
      First := 1;
      while Ok and then First <= Whole'Last loop
         Last := First;
         while Last < Whole'Last and then Whole (Last) /= LF loop
            Last := Last + 1;
         end loop;
         Number := Number + 1;
         Ok := Whole (Last) = LF;
         if Ok then
            Take (Whole (First .. Last - 1));
         end if;
         First := Last + 1;
      end loop;
      Files.Free (Whole);
      Found.Ok := Ok and then Number > 2;
   end Recall;

   ----------
   -- Find --
   ----------

   procedure Find (S : Stores.Store; Driver : String; Found : out Compiler) is
      Place : constant String :=
        Stores.Place
          (S,
           "compilers",
           GNAT.SHA256.Digest
             (Records.Image (Records.Program, Driver)
              & Records.Image (Records.Variable, Environment.First_Element)));
      Kept  : Text;
      Ok    : Boolean;
   begin
      if Driver = "" or else Driver (Driver'First) /= '/' then
         Found :=
           (Problem => +"the compiler's path is not whole", others => <>);
         return;
      end if;
      Recall (Place, Found);
      if not Found.Ok then
         Make (Driver, Found, Kept);
         if Found.Ok then
            Files.Replace (Place, To_String (Kept), Ok);
         end if;
      end if;
   exception
      when Ada.Directories.Name_Error | Ada.Directories.Use_Error =>
         Found :=
           (Problem => +"the compiler has a strange path", others => <>);
   end Find;

end Adacache.Shell.Compilers;
