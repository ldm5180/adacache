--  A whole .ali file: the sources it names, and its text with their times
--  taken out or put in.

package Adacache.Shell.Ali_Texts is

   type Ali is record
      Ok      : Boolean := False;  --  it names a source, and all lines read
      Sources : Word_List;         --  each source's name, rooted
      Times   : Word_List;         --  and its time, as the .ali has it
      Blank   : Text;              --  the text, every time the same, paths
      --  rooted, less the switches added
   end record;

   function Read (Text_Read, Root : String) return Ali;

   --  A blank text with the times of its sources, in their order, and paths
   --  from this root.
   function Filled (Blank, Root : String; Times : Word_List) return String;

   --  A file's last-modified time as an .ali has it.
   function Time_Of (Seconds : Long_Long_Integer) return String;

end Adacache.Shell.Ali_Texts;
