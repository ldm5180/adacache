with AUnit.Assertions; use AUnit.Assertions;

with Adacache.Records; use Adacache.Records;

package body Adacache_Records_Tests is

   use AUnit.Test_Cases.Registration;

   procedure Test_Boundaries (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      Assert
        (Image (Argument, "ab") & Image (Argument, "c")
         /= Image (Argument, "a") & Image (Argument, "bc"),
         "ab c is not a bc");
      Assert
        (Image (Argument, "") & Image (Argument, "x")
         /= Image (Argument, "x") & Image (Argument, ""),
         "an empty argument has its place");
      Assert
        (Image (Argument, "x") & Image (Argument, "y")
         /= Image (Argument, "y") & Image (Argument, "x"),
         "the order counts");
   end Test_Boundaries;

   procedure Test_Kinds (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
   begin
      for A in Kind loop
         for B in Kind loop
            Assert
              ((Image (A, "x") = Image (B, "x")) = (A = B),
               A'Image & " and " & B'Image);
         end loop;
      end loop;
   end Test_Kinds;

   procedure Test_Read_Back (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Text        : constant String :=
        Image (Command_Name, "one")
        & Image (Argument, "")
        & Image (File, "three");
      K           : Kind;
      First, Last : Natural;
      Ok          : Boolean;
   begin
      Next (Text, 1, K, First, Last, Ok);
      Assert (Ok and then K = Command_Name, "the first is a name");
      Assert (Text (First .. Last) = "one", "it says one");
      Next (Text, Last + 1, K, First, Last, Ok);
      Assert (Ok and then K = Argument, "the second is an argument");
      Assert (Last = First - 1, "it is empty");
      Next (Text, Last + 1, K, First, Last, Ok);
      Assert (Ok and then K = File, "the third is a file");
      Assert (Text (First .. Last) = "three", "it says three");
      Assert (Last = Text'Last, "and nothing is left");
      Next (Text, Last + 1, K, First, Last, Ok);
      Assert (not Ok, "past the end there is no record");
   end Test_Read_Back;

   procedure Test_Cut_Short (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Text        : constant String := Image (Command_Name, "one");
      K           : Kind;
      First, Last : Natural;
      Ok          : Boolean;
   begin
      for Cut in 0 .. Text'Last - 1 loop
         Next (Text (1 .. Cut), 1, K, First, Last, Ok);
         Assert (not Ok, "cut to" & Cut'Image);
      end loop;
   end Test_Cut_Short;

   procedure Test_Nonsense (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Good        : constant String := Image (Command_Name, "one");
      Bad         : String := Good;
      K           : Kind;
      First, Last : Natural;
      Ok          : Boolean;
   begin
      Bad (1) := Character'Val (255);
      Next (Bad, 1, K, First, Last, Ok);
      Assert (not Ok, "no kind has that code");
      Bad := Good;
      Bad (2) := Character'Val (255);
      Next (Bad, 1, K, First, Last, Ok);
      Assert (not Ok, "a length no text can have");
   end Test_Nonsense;

   overriding
   procedure Register_Tests (T : in out Test) is
   begin
      Register_Routine
        (T,
         Test_Boundaries'Access,
         "where one record ends and the next starts is in the text");
      Register_Routine
        (T, Test_Kinds'Access, "one content under two kinds is two records");
      Register_Routine
        (T, Test_Read_Back'Access, "each record of a text reads back in turn");
      Register_Routine
        (T,
         Test_Cut_Short'Access,
         "a text cut anywhere holds no whole record");
      Register_Routine
        (T,
         Test_Nonsense'Access,
         "an unknown kind or a length past the end is refused");
   end Register_Tests;

   overriding
   function Name (T : Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Adacache.Records");
   end Name;

end Adacache_Records_Tests;
