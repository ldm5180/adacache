--  The tool run as a user runs it, on the probe, in a folder and with a
--  cache of its own.

with Adacache.Shell; use Adacache.Shell;

package Tool_Runs is

   type Bench is record
      Top  : Text;             --  where the probe is, and data/ to read
      Path : Text;             --  PATH
      Mode : Text := +"";      --  ADACACHE

      Own_Proc : Boolean := False;
   end record;

   function Top_Dir (B : Bench) return String
   is (To_String (B.Top));

   function New_Bench return Bench;

   --  Runs the probe under the tool, declared: data/ to read, out/ to write
   --  in, PROBE_DECLARED.
   procedure Expect
     (B : Bench; Command : Word_List; Code : Integer; Output : String := "");

   --  What the tool itself said in the last Expect.
   procedure Expect_Said (B : Bench; Says : String);

   --  The probe without the tool.
   procedure Expect_Plain (B : Bench; Command : Word_List; Code : Integer);

   --  The same command under two tools at once.
   procedure Expect_Two (B : Bench; Command : Word_List);

   --  The tool's other actions.
   procedure Expect_Tool
     (B : Bench; Words : Word_List; Code : Integer; Says : String);

   function Has_Entries (B : Bench) return Boolean;
   function Work_Is_Empty (B : Bench) return Boolean;

   --  Every entry, half as long.
   procedure Cut_Entries (B : Bench);

end Tool_Runs;
