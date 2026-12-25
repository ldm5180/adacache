with Ada.Directories;
with Ada.Environment_Variables;
with AUnit.Assertions; use AUnit.Assertions;
with GNAT.OS_Lib;

with Adacache.Shell; use Adacache.Shell;
with Adacache.Shell.Files;
with Scratch;        use Scratch;
with Tool_Runs;      use Tool_Runs;

package body Adacache_Builds_Tests is

   use AUnit.Test_Cases.Registration;
   use type Files.Status;

   LF : constant Character := ASCII.LF;

   --  One hit in this many is compiled, so none is by chance.
   Hardly_Ever : constant Text := +"1000000";

   function Found (Program : String) return String is
      Path : GNAT.OS_Lib.String_Access :=
        GNAT.OS_Lib.Locate_Exec_On_Path (Program);
   begin
      return Result : constant String := Path.all do
         GNAT.OS_Lib.Free (Path);
      end return;
   end Found;

   --  A program of a main and a package, and its project.
   function New_Tree return Bench is
      B : Bench := New_Bench;

      procedure Write (Name, Text : String) is
      begin
         Put (Top_Dir (B) & "/" & Name, Text, 8#644#);
         Age (Top_Dir (B) & "/" & Name);
      end Write;
   begin
      B.Path := +Ada.Environment_Variables.Value ("PATH");
      Ada.Directories.Create_Path (Top_Dir (B) & "/src");
      Write
        ("t.gpr",
         "project T is"
         & LF
         & "   for Source_Dirs use (""src"");"
         & LF
         & "   for Object_Dir use ""obj"";"
         & LF
         & "   for Create_Missing_Dirs use ""True"";"
         & LF
         & "   for Main use (""a.adb"");"
         & LF
         & "   package Compiler is"
         & LF
         & "      for Default_Switches (""Ada"") use (""-g"", ""-O1"");"
         & LF
         & "   end Compiler;"
         & LF
         & "end T;"
         & LF);
      Write ("src/p.ads", "package P is procedure Q; end P;" & LF);
      Write
        ("src/p.adb", "package body P is procedure Q is null; end P;" & LF);
      Write ("src/a.adb", "with P; procedure A is begin P.Q; end A;" & LF);
      return B;
   end New_Tree;

   procedure Configure (B : Bench) is
   begin
      Expect_Tool
        (B,
         ["config", "--root", ".", "--output", "adacache.cgpr"],
         Code => 0,
         Says => "");
   end Configure;

   procedure Build (B : Bench; Plainly : Boolean := False) is
      Words : Word_List := ["gprbuild", "-q", "-p", "-s", "-P", "t.gpr"];
   begin
      if not Plainly then
         Words.Append ("--config=adacache.cgpr");
      end if;
      Expect_Program (B, Found ("gprbuild"), Words, Code => 0);
      Expect_Program (B, Top_Dir (B) & "/obj/a", ["obj/a"], Code => 0);
   end Build;

   procedure Expect_Stat (B : Bench; Label, Value : String) is
      Line : String (1 .. 34) := [others => ' '];
   begin
      Line (1 .. Label'Length) := Label;
      Expect_Tool (B, ["stats"], Code => 0, Says => Line & Value & LF);
   end Expect_Stat;

   --  None was so much as asked about.
   procedure Expect_No_Compiles (B : Bench) is
   begin
      Assert
        (not Ada.Directories.Exists
               (To_String (Cache_Of (B)) & "/adacache/compiled"),
         "no compile is in the journal");
   end Expect_No_Compiles;

   procedure Clean (B : Bench) is
      Ok : Boolean := True;
   begin
      for Name of Word_List'["a.o", "a.ali", "p.o", "p.ali", "a", "a.bexch"]
      loop
         GNAT.OS_Lib.Delete_File (Top_Dir (B) & "/obj/" & Name, Ok);
         Assert (Ok, Name & " was made");
      end loop;
   end Clean;

   procedure Test_Build (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      B     : Bench := New_Tree;
      Other : Bench := New_Tree;
   begin
      --  Three compiles: A, P and the main program that the binder writes,
      --  which is another each time and is left alone.
      B.Mode := +"on";
      B.Recheck := Hardly_Ever;
      Configure (B);
      Build (B);
      Expect_Stat (B, "compiles", "3");
      Expect_Stat (B, "compiles left alone", "1");
      Expect_Stat (B, "compiles served", "0");
      Build (B);
      Expect_Stat (B, "compiles", "3");
      Clean (B);
      Build (B);
      Expect_Stat (B, "compiles", "6");
      Expect_Stat (B, "compiles served", "2");
      Build (B);
      Expect_Stat (B, "compiles", "6");
      --  Another checkout with the same cache.
      Other.Mode := +"on";
      Other.Recheck := Hardly_Ever;
      Other.Cache := Cache_Of (B);
      Configure (Other);
      Build (Other);
      Expect_Stat (B, "compiles served", "4");
      Build (Other);
      Expect_Stat (B, "compiles", "9");
      --  With every hit compiled, each comes out as it was stored.
      Other.Recheck := +"1";
      Clean (Other);
      Build (Other);
      Expect_Stat (B, "compiles served", "4");
      Expect_Stat (B, "compiles that were hits", "6");
      Expect_Stat (B, "false hits of compiles", "0");
   end Test_Build;

   --  gprbuild compiles all again when the switches it gives are others, so
   --  they are the same with the cache and without.
   procedure Test_Change (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      B : Bench := New_Tree;

      function Object return Files.Status
      is (Files.Look (Top_Dir (B) & "/obj/p.o"));
      Made : Files.Status;
   begin
      B.Mode := +"on";
      B.Recheck := Hardly_Ever;
      Configure (B);
      Build (B, Plainly => True);
      Made := Object;
      Build (B);
      Assert (Object = Made, "what was compiled plainly stays");
      Clean (B);
      Build (B);
      Made := Object;
      Build (B, Plainly => True);
      Assert (Object = Made, "and what the cache was asked for");
      Expect_Stat (B, "compiles", "3");
   end Test_Change;

   --  What is compiled outside the folder is not looked up and not stored.
   procedure Test_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      B : Bench := New_Tree;

      procedure Configure (Only : String) is
      begin
         Expect_Tool
           (B,
            ["config",
             "--root",
             ".",
             "--only",
             Only,
             "--output",
             "adacache.cgpr"],
            Code => 0,
            Says => "");
      end Configure;
   begin
      B.Mode := +"on";
      B.Recheck := Hardly_Ever;
      --  A folder whose name only starts the same is another.
      for Elsewhere of Word_List'["lib", "ob", "obj/deeper"] loop
         Configure (Elsewhere);
         Build (B);
         Expect_No_Compiles (B);
         Clean (B);
      end loop;
      Configure ("obj");
      Build (B);
      Expect_Stat (B, "compiles", "3");
      Clean (B);
      Build (B);
      Expect_Stat (B, "compiles served", "2");
      --  Nor is anything served there.
      Clean (B);
      Configure ("lib");
      Build (B);
      Expect_Stat (B, "compiles", "6");
      Expect_Stat (B, "compiles served", "2");
      --  The folder it runs in may be the one named.
      Clean (B);
      Configure (".");
      Build (B);
      Expect_Stat (B, "compiles served", "4");
   end Test_Only;

   procedure Test_Config (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      B : constant Bench := New_Tree;
   begin
      Expect_Tool (B, ["config"], Code => 2, Says => "--output");
      Expect_Tool
        (B,
         ["config", "--root", "a=b", "--output", "x"],
         Code => 1,
         Says => "root");
      Expect_Tool
        (B,
         ["config", "--only", "a b", "--output", "x"],
         Code => 1,
         Says => "a b");
      Expect_Tool
        (B,
         ["config", "--output", "x", "--", "--no-such-option"],
         Code => 1,
         Says => "gprconfig");
      Expect_Tool
        (B,
         ["config", "--root", "it's", "--output", "x"],
         Code => 1,
         Says => "it's");
      Assert (not Ada.Directories.Exists (Top_Dir (B) & "/x"), "nothing left");
      Assert
        (not Ada.Directories.Exists (Top_Dir (B) & "/x.sh"), "and no script");
   end Test_Config;

   --  The compiler's own exit code, and its words when it is left alone.
   procedure Test_Compile (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      B : Bench := New_Tree;
   begin
      Expect_Tool (B, ["compile"], Code => 2, Says => "--");
      for Mode of Word_List'["", "off", "on", "wrong"] loop
         B.Mode := +Mode;
         Expect_Tool
           (B, ["compile", "--", Found ("gcc"), "-dumpversion"], 0, "1");
         Expect_Tool
           (B,
            ["compile",
             "--",
             Found ("gcc"),
             "-c",
             "-x",
             "ada",
             "-gnatA",
             "src/none.adb"],
            Code => 1,
            Says => "none.adb");
      end loop;
      Expect_Tool
        (B, ["compile", "--", "/none/such", "-c"], 127, "/none/such");
   end Test_Compile;

   overriding
   procedure Register_Tests (T : in out Test) is
   begin
      Register_Routine (T, Test_Build'Access, "a build, and one served");
      Register_Routine (T, Test_Change'Access, "with the cache and without");
      Register_Routine (T, Test_Only'Access, "a build outside the folder");
      Register_Routine (T, Test_Config'Access, "a configuration refused");
      Register_Routine (T, Test_Compile'Access, "a compile left alone");
   end Register_Tests;

   overriding
   function Name (T : Test) return AUnit.Message_String
   is (AUnit.Format ("whole builds"));

end Adacache_Builds_Tests;
