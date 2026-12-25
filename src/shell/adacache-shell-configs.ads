--  A configuration project that has gprbuild compile Ada through this tool.

package Adacache.Shell.Configs is

   --  What gprconfig writes for Ada, and for what the words for it ask, goes
   --  to Output, with a script as the Ada compiler: Output.sh, written too,
   --  which has this tool run the real one.  Root is "" for none, and Only,
   --  the folder whose compiles are cached, "" for every one.  Problem says
   --  why there is no file; "" when there is one.
   procedure Write
     (Root, Only, Output : String; Words : Word_List; Problem : out Text);

end Adacache.Shell.Configs;
