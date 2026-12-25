--  Running a program: an empty input, the environment given and no other,
--  and its exit code.

package Adacache.Shell.Processes is

   Not_Started : constant Integer := -1;

   --  The program's exit code, 128 and the number of the signal that killed
   --  it, or Not_Started.  Arguments begins with the name it is called by.
   --  Each stream goes to its file; with Echo each is copied to this
   --  process's own as it comes.  With Own_Mask what it creates has this
   --  process's creation mask, and 022 otherwise.
   function Run
     (Program                  : String;
      Arguments, Environment   : Word_List;
      Output_Path, Errors_Path : String;
      Echo                     : Boolean;
      Own_Mask                 : Boolean := False) return Integer;

   --  What the two files hold, on this process's own streams.
   procedure Show (Output_Path, Errors_Path : String);

   --  What a program that ends at once prints, "" and not Ok when it fails.
   procedure Ask
     (Program                : String;
      Arguments, Environment : Word_List;
      Answer                 : out Text;
      Ok                     : out Boolean);

end Adacache.Shell.Processes;
