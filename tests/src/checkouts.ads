--  A small checkout of Ada sources, and the real compiler run on it under
--  the cache.

with Adacache.Settings;
with Adacache.Shell;          use Adacache.Shell;
with Adacache.Shell.Compiles; use Adacache.Shell.Compiles;
with Adacache.Shell.Stores;
with Adacache.Verdicts;

package Checkouts is

   type Checkout is record
      Top    : Text;             --  src/ and obj/ are in it
      Rooted : Boolean := True;  --  Top is given as the root
   end record;

   function Path (C : Checkout; Name : String) return String
   is (To_String (C.Top) & "/" & Name);

   --  src/a.adb withs P, whose spec has a constant and whose body is
   --  separate from what A sees.
   function New_Checkout return Checkout;

   function New_Store return Stores.Store;

   --  The file's text, last changed before anything run after this.
   procedure Write (C : Checkout; Name, Text : String);

   function Compile
     (S     : Stores.Store;
      C     : Checkout;
      Extra : Word_List := [];
      Unit  : String := "a.adb";
      Mode  : Adacache.Settings.Run_Mode := Adacache.Settings.On;
      Check : Boolean := False) return Ended;

   --  What Compile must come to.
   procedure Expect
     (S      : Stores.Store;
      C      : Checkout;
      Judged : Adacache.Verdicts.Verdict;
      Why    : String;
      Extra  : Word_List := []);

   function Make_Folder (Path : String) return Boolean;

   --  Every stored compile, its object another and its checksum right.
   procedure Falsify (S : Stores.Store);

   --  The object and the .ali of A, gone or as they are.
   procedure Drop_Made (C : Checkout);
   function Object (C : Checkout) return String;
   function Ali (C : Checkout) return String;

end Checkouts;
