with Ada.Strings.Fixed;
with GNAT.OS_Lib;

with Adacache.Shell.Processes;

package body Adacache.Shell.Boxes is

   -------------------
   -- Fixed_Options --
   -------------------

   function Fixed_Options return Word_List
   is (["--unshare-all",       --  no network, no other process, no user's
        "--die-with-parent",
        "--new-session",       --  no terminal to read
        "--clearenv",
        "--hostname",
        "adacache",
        "--dev",
        "/dev"]);

   --  Both the root and /dev are memory: read-only once all is in place.
   function Closing return Word_List
   is (["--remount-ro", "/dev", "--remount-ro", "/"]);

   ----------------
   -- Add_Binds --
   ----------------

   procedure Add_Binds
     (Words : in out Word_List; Option : String; Binds : Bind_Lists.Vector) is
   begin
      for B of Binds loop
         Words.Append (Option);
         Words.Append (To_String (B.Source));
         Words.Append (To_String (B.Place));
      end loop;
   end Add_Binds;

   -------------------
   -- Add_Variables --
   -------------------

   procedure Add_Variables (Words : in out Word_List; Variables : Word_List) is
      Equals : Positive;
   begin
      for V of Variables loop
         Equals := Ada.Strings.Fixed.Index (V, "=");
         Words.Append ("--setenv");
         Words.Append (V (V'First .. Equals - 1));
         Words.Append (V (Equals + 1 .. V'Last));
      end loop;
   end Add_Variables;

   --------------
   -- Add_Proc --
   --------------

   --  The loader finds a library beside the program by /proc/self/exe.  The
   --  rest of /proc would show the command what nobody declared: when it is
   --  asked for, all but the command's own processes is hidden.
   procedure Add_Proc (Words : in out Word_List; B : Box) is
   begin
      if not B.Own_Proc then
         Words.Append_Vector
           (["--symlink", To_String (B.Program), "/proc/self/exe"]);
         return;
      end if;
      Words.Append_Vector (["--proc", "/proc"]);
      Add_Binds (Words, "--ro-bind", B.Hidden);
      for Folder of B.Emptied loop
         Words.Append_Vector (["--tmpfs", Folder, "--remount-ro", Folder]);
      end loop;
   end Add_Proc;

   ---------------
   -- Arguments --
   ---------------

   function Arguments (B : Box) return Word_List is
      Words : Word_List := Fixed_Options;
      Dir   : constant String := To_String (B.Working_Dir);
   begin
      Words.Append_Vector (["--dir", Dir]);
      Add_Proc (Words, B);
      Add_Binds (Words, "--ro-bind", B.Shown);
      Add_Binds (Words, "--bind", B.Writable);
      Add_Variables (Words, B.Variables);
      Words.Append_Vector (Closing);
      Words.Append_Vector (["--chdir", Dir, "--"]);
      Words.Append_Vector (B.Command);
      return Words;
   end Arguments;

   -------------
   -- Overlap --
   -------------

   function Holds (Outer, Inner : String) return Boolean
   is (Outer = Inner
       or else Outer = "/"
       or else (Inner'Length > Outer'Length
                and then Inner (Inner'First .. Inner'First + Outer'Length)
                         = Outer & "/"));

   function Overlap (A, B : String) return Boolean
   is (Holds (Outer => A, Inner => B) or else Holds (Outer => B, Inner => A));

   -------------
   -- Located --
   -------------

   function Located (Name : String) return String is
      use type GNAT.OS_Lib.String_Access;
      Found : GNAT.OS_Lib.String_Access :=
        GNAT.OS_Lib.Locate_Exec_On_Path (Name);
   begin
      if Found = null then
         return "";
      end if;
      return Path : constant String := Found.all do
         GNAT.OS_Lib.Free (Found);
      end return;
   end Located;

   function Program return String
   is (Located ("bwrap"));

   -----------
   -- Works --
   -----------

   function Works return Boolean is
      Bwrap   : constant String := Program;
      Trivial : constant String := Located ("true");
      Words   : Word_List := ["bwrap"];
      Unused  : Text;
      Ok      : Boolean;
   begin
      if Bwrap = "" or else Trivial = "" then
         return False;
      end if;
      Words.Append_Vector (Fixed_Options);
      Words.Append_Vector (["--ro-bind", "/", "/", "--", Trivial]);
      Processes.Ask (Bwrap, Words, [], Unused, Ok);
      return Ok;
   end Works;

end Adacache.Shell.Boxes;
