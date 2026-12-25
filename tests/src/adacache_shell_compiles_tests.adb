with Ada.Environment_Variables;
with AUnit.Assertions; use AUnit.Assertions;

with Adacache.Settings;       use Adacache.Settings;
with Adacache.Shell;          use Adacache.Shell;
with Adacache.Shell.Compiles; use Adacache.Shell.Compiles;
with Adacache.Shell.Files;
with Adacache.Shell.Stores;
with Adacache.Verdicts;       use Adacache.Verdicts;
with Checkouts;               use Checkouts;
with Scratch;                 use Scratch;

package body Adacache_Shell_Compiles_Tests is

   use AUnit.Test_Cases.Registration;

   LF : constant Character := ASCII.LF;

   Spec : constant String :=
     "package P is"
     & LF
     & "   Size : constant := 3;"
     & LF
     & "   function Next (X : Integer) return Integer;"
     & LF
     & "end P;"
     & LF;

   procedure Test_Serve (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      S : constant Stores.Store := New_Store;
      C : constant Checkout := New_Checkout;
   begin
      Expect (S, C, Run_New, "the first is compiled");
      declare
         Made     : constant String := Object (C);
         Said     : constant String := Ali (C);
         Compiled : Ended;
      begin
         Drop_Made (C);
         Expect (S, C, Serve, "the second is served");
         Assert (Object (C) = Made, "the same object");
         Assert (Ali (C) = Said, "the same .ali");
         Assert (not Has (Said, "prefix-map"), "the added switch is not told");
         Compiled := Compile (S, C, Mode => Watch);
         Assert (Compiled.Judged = Run_Watching, "watch compiles");
         Assert (not Compiled.False_Hit, "and it is the same");
         Compiled := Compile (S, C, Check => True);
         Assert (Compiled.Judged = Run_Recheck, "one in N is compiled");
         Assert (not Compiled.False_Hit, "and it is the same");
      end;
   end Test_Serve;

   --  The served .ali has the times of this checkout's own files, or
   --  gprbuild would compile the unit again.
   procedure Test_Elsewhere (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      S       : constant Stores.Store := New_Store;
      One     : constant Checkout := New_Checkout;
      Another : constant Checkout := New_Checkout;
   begin
      Age (Path (Another, "src/p.ads"));
      Expect (S, One, Run_New, "compiled in one checkout");
      Expect (S, Another, Serve, "served in another");
      Assert (Object (One) = Object (Another), "the same object");
      declare
         Served   : constant String := Ali (Another);
         Compiled : constant Ended := Compile (S, Another, Mode => Watch);
      begin
         Assert (Compiled.Judged = Run_Watching, "compiled there too");
         Assert (not Compiled.False_Hit, "to the same");
         Assert (Ali (Another) = Served, "with its own files' times");
         Assert (Ali (One) /= Served, "which are not the other's");
      end;
      Assert
        (not Has (Object (One), Path (One, "src")), "it names no checkout");
   end Test_Elsewhere;

   --  An .ali names a file of pragmas by its whole path.
   procedure Test_Pragmas_Elsewhere
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      S       : constant Stores.Store := New_Store;
      One     : constant Checkout := New_Checkout;
      Another : constant Checkout := New_Checkout;

      procedure Expect_With (C : Checkout; Judged : Verdict; Other : Checkout)
      is
         Pragmas : constant String := Path (C, "one.adc");
         Extra   : Word_List;
      begin
         Extra.Append ("-gnatec=" & Pragmas);
         Write (C, "one.adc", "pragma Assertion_Policy (Check);" & LF);
         Expect (S, C, Judged, "with pragmas", Extra);
         Assert (Has (Ali (C), "D " & Pragmas), "it names its own file");
         Assert (not Has (Ali (C), To_String (Other.Top)), "and no other's");
      end Expect_With;
   begin
      Expect_With (One, Run_New, Another);
      Expect_With (Another, Serve, One);
   end Test_Pragmas_Elsewhere;

   procedure Test_Unrooted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      S       : constant Stores.Store := New_Store;
      One     : Checkout := New_Checkout;
      Another : Checkout := New_Checkout;
   begin
      One.Rooted := False;
      Another.Rooted := False;
      Expect (S, One, Run_New, "compiled with no root");
      Expect (S, One, Serve, "served at the same path");
      Expect (S, Another, Run_New, "at another path it is another unit");
   end Test_Unrooted;

   --  Whatever could change the object makes it a new compile.
   procedure Test_Must_Miss (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      S : constant Stores.Store := New_Store;
      C : constant Checkout := New_Checkout;
   begin
      Expect (S, C, Run_New, "the first");
      Write (C, "src/p.ads", Spec & "--  more" & LF);
      Expect (S, C, Run_New, "a comment more in a spec it withs");
      Write (C, "src/p.ads", "--  more" & LF & Spec);
      Expect (S, C, Run_New, "a line number moved");
      Write (C, "src/p.ads", Spec);
      Expect (S, C, Serve, "all as it was");
      Expect (S, C, Run_New, "another switch", Extra => ["-O2"]);
      Expect (S, C, Run_New, "a switch twice", Extra => ["-g"]);
      Write (C, "src/new.ads", "package New_One is end New_One;" & LF);
      Expect (S, C, Run_New, "a new source in the folder");
      Write (C, "src/note.txt", "text");
      Expect (S, C, Serve, "a file that is no source");
   end Test_Must_Miss;

   --  A body in a folder that is searched first hides the one compiled with.
   procedure Test_Hidden (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      S     : constant Stores.Store := New_Store;
      C     : constant Checkout := New_Checkout;
      Extra : Word_List;
   begin
      Assert
        (Make_Folder (Path (C, "first")), "a folder to be searched first");
      Extra.Append ("-I" & Path (C, "first"));
      Write (C, "first/readme", "");
      Expect (S, C, Run_New, "with an empty folder first", Extra);
      Expect (S, C, Serve, "again", Extra);
      Write (C, "first/q.ads", "package Q is end Q;" & LF);
      Expect (S, C, Run_New, "a source where there was none", Extra);
   end Test_Hidden;

   procedure Test_Pragmas (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      S     : constant Stores.Store := New_Store;
      C     : constant Checkout := New_Checkout;
      Extra : Word_List;
   begin
      Extra.Append ("-gnatec=" & Path (C, "one.adc"));
      Write (C, "one.adc", "pragma Assertion_Policy (Check);" & LF);
      Expect (S, C, Run_New, "with pragmas", Extra);
      Expect (S, C, Serve, "with the same pragmas", Extra);
      Write (C, "one.adc", "pragma Assertion_Policy (Ignore);" & LF);
      Expect (S, C, Run_New, "with others in the same file", Extra);
      Extra := ["-gnatem=" & Path (C, "map")];
      Write (C, "map", "p%s" & LF & "p.ads" & LF & Path (C, "src/p.ads") & LF);
      Expect (S, C, Run_New, "with a mapping", Extra);
      Expect (S, C, Serve, "with the same mapping", Extra);
      Assert
        (not Has (Text_Of (Path (C, "map")), "a.adb"),
         "GNAT did not write in it");
      Assert (Make_Folder (Path (C, "other")), "another folder");
      Write (C, "other/p.ads", Spec & "--  other" & LF);
      Write
        (C, "map", "p%s" & LF & "p.ads" & LF & Path (C, "other/p.ads") & LF);
      Expect (S, C, Run_New, "the unit is elsewhere", Extra);
   end Test_Pragmas;

   procedure Test_Search_File (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Variable : constant String := "ADA_PRJ_INCLUDE_FILE";
      S        : constant Stores.Store := New_Store;
      C        : constant Checkout := New_Checkout;
   begin
      Assert (Make_Folder (Path (C, "more")), "a folder in the file");
      Write (C, "more/q.ads", "package Q is end Q;" & LF);
      Write (C, "list", Path (C, "more") & LF);
      Set_It (Variable, Path (C, "list"));
      Expect (S, C, Run_New, "with a file of folders");
      Expect (S, C, Serve, "again");
      Write (C, "more/r.ads", "package R is end R;" & LF);
      Expect (S, C, Run_New, "a new source in one of them");
      Unset_It (Variable);
      Expect (S, C, Run_New, "without the file");
   end Test_Search_File;

   --  What cannot be stored is compiled as ever.
   procedure Test_Not_Stored (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      S : constant Stores.Store := New_Store;
      C : constant Checkout := New_Checkout;

      procedure Refuse (Unit, Text, Why : String; Code : Integer) is
      begin
         Write (C, "src/" & Unit, Text);
         for Round in 1 .. 2 loop
            declare
               Found : constant Ended := Compile (S, C, Unit => Unit);
            begin
               Assert (Found.Judged = Run_New, Why & Found.Judged'Image);
               Assert (not Found.Stored, Why);
               Assert ((Found.Code = 0) = (Code = 0), Why & ": its code");
            end;
         end loop;
      end Refuse;
   begin
      Refuse ("bad.ads", "package Bad is" & LF, "an error", Code => 1);
      Refuse
        ("loud.adb",
         "procedure Loud is X : Integer := 1; begin null; end Loud;" & LF,
         "a warning",
         Code => 0);
      Refuse
        ("dated.adb",
         "with GNAT.Source_Info; with GNAT.IO;"
         & LF
         & "procedure Dated is"
         & LF
         & "begin"
         & LF
         & "   GNAT.IO.Put (GNAT.Source_Info.Compilation_Time);"
         & LF
         & "end Dated;"
         & LF,
         "the time in the object",
         Code => 0);
      --  The time is asked for in a spec, and is in the object of its user.
      Write
        (C,
         "src/clock.ads",
         "with GNAT.Source_Info;"
         & LF
         & "package Clock is"
         & LF
         & "   procedure Put (T : String := GNAT.Source_Info.Compilation_Time);"
         & LF
         & "end Clock;"
         & LF);
      Refuse
        ("user.adb",
         "with Clock; procedure User is begin Clock.Put; end User;" & LF,
         "the time from a spec",
         Code => 0);
      --  GNAT knows the function by its name, whoever declares it.
      Refuse
        ("own.adb",
         "with GNAT.IO;"
         & LF
         & "procedure Own is"
         & LF
         & "   function Compilation_Date return String;"
         & LF
         & "   pragma Import (Intrinsic, Compilation_Date);"
         & LF
         & "begin"
         & LF
         & "   GNAT.IO.Put (Compilation_Date);"
         & LF
         & "end Own;"
         & LF,
         "the date from a function of one's own",
         Code => 0);
      --  Its line is no time.
      Write
        (C,
         "src/line.adb",
         "with GNAT.Source_Info; with GNAT.IO;"
         & LF
         & "procedure Line is"
         & LF
         & "begin"
         & LF
         & "   GNAT.IO.Put (GNAT.Source_Info.Line);"
         & LF
         & "end Line;"
         & LF);
      Assert (Compile (S, C, Unit => "line.adb").Stored, "the line is stored");
   end Test_Not_Stored;

   --  Nothing is compiled here then: the caller does, as without the cache.
   procedure Test_Plain (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      S      : constant Stores.Store := New_Store;
      Closed : Stores.Store;
      C      : constant Checkout := New_Checkout;
      Found  : Ended;
   begin
      Found := Compile (S, C, Extra => ["-fprofile-arcs"]);
      Assert (Found.Judged = Run_Unread, "a switch it does not know");
      Assert (Is_Plain (Found), "is left to the caller");
      Assert (Has (To_String (Found.Reason), "-fprofile-arcs"), "and named");
      Found := Compile (S, C, Mode => Off);
      Assert (Found.Judged = Run_Off and then Is_Plain (Found), "off");
      Found := Compile (Closed, C);
      Assert
        (Found.Judged = Run_No_Sandbox and then Is_Plain (Found), "no store");
      for Name of Word_List'["ADA_INCLUDE_PATH", "GCC_EXEC_PREFIX"] loop
         Assert
           (not Ada.Environment_Variables.Exists (Name), Name & " is not set");
         Set_It (Name, "/none");
         Found := Compile (S, C);
         Unset_It (Name);
         Assert (Found.Judged = Run_Unread, Name);
      end loop;
      Assert
        (not Is_Plain (Compile (S, C)), "and then it is compiled as usual");
   end Test_Plain;

   procedure Test_Damaged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      S : constant Stores.Store := New_Store;
      C : constant Checkout := New_Checkout;

      procedure Spoil (Folder : String) is
         Names : Word_List;
         Ok    : Boolean;
      begin
         Files.Names_In (Stores.Place (S, Folder), Names, Ok);
         Assert (Ok and then not Names.Is_Empty, Folder & " has files");
         for Name of Names loop
            declare
               Where : constant String := Stores.Place (S, Folder, Name);
               Text  : String := Text_Of (Where);
            begin
               Text (Text'Last) := '?';
               Put (Where, Text, 8#600#);
            end;
         end loop;
      end Spoil;
   begin
      Expect (S, C, Run_New, "the first");
      Spoil ("compiles");
      Expect (S, C, Run_Damaged, "its entry is damaged");
      Expect (S, C, Serve, "and written anew");
      Spoil ("lists");
      Expect (S, C, Run_New, "its list is damaged");
      Spoil ("compilers");
      Expect (S, C, Serve, "what is known of the compiler is made anew");
   end Test_Damaged;

   --  An entry that is whole, under the right key, and wrong.
   procedure Test_False_Hit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      S     : constant Stores.Store := New_Store;
      C     : constant Checkout := New_Checkout;
      Found : Ended;
      Ok    : Boolean;
   begin
      Expect (S, C, Run_New, "the first");
      Falsify (S);
      Found := Compile (S, C, Mode => Watch);
      Assert (Found.False_Hit, "watch sees it");
      Assert (Found.Code = 0, "and the compile's own result stands");
      Found := Compile (S, C);
      Assert (Found.Judged = Run_Stopped, "nothing is served after it");
      Assert (Is_Plain (Found), "nor compiled here");
      Stores.Lift (S, Stopped_Name, Ok);
      Assert (Ok, "until a person says so");
      Expect (S, C, Run_New, "the false one is gone");
   end Test_False_Hit;

   overriding
   procedure Register_Tests (T : in out Test) is
   begin
      Register_Routine (T, Test_Serve'Access, "a unit is served");
      Register_Routine (T, Test_Elsewhere'Access, "from another checkout");
      Register_Routine
        (T, Test_Pragmas_Elsewhere'Access, "with a file of pragmas");
      Register_Routine (T, Test_Unrooted'Access, "but not without a root");
      Register_Routine (T, Test_Must_Miss'Access, "whatever counts is a miss");
      Register_Routine (T, Test_Hidden'Access, "a source where none was");
      Register_Routine (T, Test_Pragmas'Access, "pragmas and mappings");
      Register_Routine (T, Test_Search_File'Access, "a file of folders");
      Register_Routine (T, Test_Not_Stored'Access, "what is never stored");
      Register_Routine (T, Test_Plain'Access, "what is left to the caller");
      Register_Routine (T, Test_Damaged'Access, "a damaged store is a miss");
      Register_Routine (T, Test_False_Hit'Access, "a false hit stops it");
   end Register_Tests;

   overriding
   function Name (T : Test) return AUnit.Message_String
   is (AUnit.Format ("Adacache.Shell.Compiles"));

end Adacache_Shell_Compiles_Tests;
