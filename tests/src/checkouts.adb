with Ada.Directories;
with AUnit.Assertions; use AUnit.Assertions;
with GNAT.OS_Lib;
with GNAT.SHA256;

with Adacache.Compile_Entries;
with Adacache.Records;
with Adacache.Shell.Files;
with Adacache.Shell.Posix;
with Scratch;

package body Checkouts is

   package Files renames Adacache.Shell.Files;

   LF : constant Character := ASCII.LF;

   function Compiler return String is
      Found : GNAT.OS_Lib.String_Access :=
        GNAT.OS_Lib.Locate_Exec_On_Path ("gcc");
   begin
      return Result : constant String := Found.all do
         GNAT.OS_Lib.Free (Found);
      end return;
   end Compiler;

   --  Until a file made now is newer than the one at Path: no sleep, and the
   --  clock that is waited for is the one files are stamped with.
   procedure Settle (Path : String) is
      Mark : constant String := Path & ".mark";
   begin
      loop
         Scratch.Put (Mark, "", 8#644#);
         declare
            Settled : constant Boolean :=
              Files.Is_Older (Files.Look (Path), Files.Look (Mark));
            Gone    : constant Boolean := Adacache.Shell.Posix.Unlink (Mark);
         begin
            Assert (Gone, "the mark is gone");
            exit when Settled;
         end;
      end loop;
   end Settle;

   procedure Write (C : Checkout; Name, Text : String) is
   begin
      Scratch.Put (Path (C, Name), Text, 8#644#);
      Settle (Path (C, Name));
      Settle (Ada.Directories.Containing_Directory (Path (C, Name)));
   end Write;

   function New_Checkout return Checkout is
      C : constant Checkout := (Top => +Scratch.Fresh, others => <>);
   begin
      Ada.Directories.Create_Path (Path (C, "src"));
      Ada.Directories.Create_Path (Path (C, "obj"));
      Write
        (C,
         "src/p.ads",
         "package P is"
         & LF
         & "   Size : constant := 3;"
         & LF
         & "   function Next (X : Integer) return Integer;"
         & LF
         & "end P;"
         & LF);
      Write
        (C,
         "src/p.adb",
         "package body P is"
         & LF
         & "   function Next (X : Integer) return Integer is (X + 1);"
         & LF
         & "end P;"
         & LF);
      Write
        (C,
         "src/a.adb",
         "with P;"
         & LF
         & "procedure A is"
         & LF
         & "   X : Integer := P.Size;"
         & LF
         & "begin"
         & LF
         & "   X := P.Next (X);"
         & LF
         & "   if X /= 4 then"
         & LF
         & "      raise Program_Error;"
         & LF
         & "   end if;"
         & LF
         & "end A;"
         & LF);
      return C;
   end New_Checkout;

   function New_Store return Stores.Store is
      Ok : Boolean;
   begin
      return S : Stores.Store do
         Stores.Open (S, Scratch.Fresh & "/store", Ok);
         Assert (Ok, "the store opens");
      end return;
   end New_Store;

   function Compile
     (S     : Stores.Store;
      C     : Checkout;
      Extra : Word_List := [];
      Unit  : String := "a.adb";
      Mode  : Adacache.Settings.Run_Mode := Adacache.Settings.On;
      Check : Boolean := False) return Ended
   is
      Here   : constant String := Ada.Directories.Current_Directory;
      Words  : Word_List :=
        [Compiler, "-c", "-x", "ada", "-gnatA", "-g", "-gnatwa"];
      Result : Ended;
   begin
      Words.Append ("-I" & Path (C, "src"));
      Words.Append_Vector (Extra);
      Words.Append (Path (C, "src/" & Unit));
      Ada.Directories.Set_Directory (Path (C, "obj"));
      Run
        (S,
         Mode,
         Check,
         (Root        => (if C.Rooted then C.Top else +""),
          Working_Dir => +Path (C, "obj"),
          Command     => Words),
         Result);
      Ada.Directories.Set_Directory (Here);
      return Result;
   end Compile;

   procedure Expect
     (S      : Stores.Store;
      C      : Checkout;
      Judged : Adacache.Verdicts.Verdict;
      Why    : String;
      Extra  : Word_List := [])
   is
      use type Adacache.Verdicts.Verdict;
      Found : constant Ended := Compile (S, C, Extra);
   begin
      Assert
        (Found.Judged = Judged,
         Why & ": " & Found.Judged'Image & ' ' & To_String (Found.Reason));
      Assert (Found.Code = 0, Why & ": it compiles");
      Assert (not Found.False_Hit, Why & ": no false hit");
      --  As GNAT leaves them: gprbuild compiles again when the .ali is newer.
      Assert
        (not Files.Is_Older
               (Files.Look (Path (C, "obj/a.o")),
                Files.Look (Path (C, "obj/a.ali"))),
         Why & ": the object is no older than its .ali");
   end Expect;

   function Make_Folder (Path : String) return Boolean
   is (Adacache.Shell.Posix.Make_Folder (Path, 8#755#));

   procedure Falsify (S : Stores.Store) is
      Names : Word_List;
      Ok    : Boolean;
   begin
      Files.Names_In (Stores.Place (S, "compiles"), Names, Ok);
      Assert (Ok and then not Names.Is_Empty, "there are entries");
      for Name of Names loop
         declare
            Where : constant String := Stores.Place (S, "compiles", Name);
            Text  : constant String := Scratch.Text_Of (Where);
            E     : constant Adacache.Compile_Entries.Layout :=
              Adacache.Compile_Entries.Parse (Text);
            Head  : constant String :=
              Adacache.Compile_Entries.Head
                (Name, Text (E.Ali.First .. E.Ali.Last), "another");
         begin
            Scratch.Put
              (Where,
               Head
               & Adacache.Records.Image
                   (Adacache.Records.Checksum, GNAT.SHA256.Digest (Head)),
               8#600#);
         end;
      end loop;
   end Falsify;

   procedure Drop_Made (C : Checkout) is
   begin
      for Name of Word_List'["obj/a.o", "obj/a.ali"] loop
         Assert
           (Adacache.Shell.Posix.Unlink (Path (C, Name)), Name & " was there");
      end loop;
   end Drop_Made;

   function Object (C : Checkout) return String
   is (Scratch.Text_Of (Path (C, "obj/a.o")));

   function Ali (C : Checkout) return String
   is (Scratch.Text_Of (Path (C, "obj/a.ali")));

end Checkouts;
