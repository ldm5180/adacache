--  A configuration project that has gprbuild compile Ada through this tool.

package Adacache.Shell.Configs is

   --  What gprconfig writes for Ada, and for what the words for it ask, with
   --  this tool in front of the Ada compiler, goes to Output.  Root is "" for
   --  none.  Problem says why there is no file; "" when there is one.
   procedure Write
     (Root, Output : String; Words : Word_List; Problem : out Text);

end Adacache.Shell.Configs;
