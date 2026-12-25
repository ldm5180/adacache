--  What the dynamic loader loads with a program.

package Adacache.Shell.Libraries is

   --  The loader and every library it would load for the program at Path in
   --  that environment, none for a static program.  Problem says why there is
   --  no answer; "" when there is one.
   procedure List
     (Path        : String;
      Environment : Word_List;
      Found       : out Word_List;
      Problem     : out Text);

end Adacache.Shell.Libraries;
