--  A path as it would be in any checkout: "@" stands for the checkout's root.
--  A root of "" is none, and every path is then left as it is.

package Adacache.Shell.Roots is

   function Rooted (Path, Root : String) return String
   is (if Root = ""
       then Path
       elsif Path = Root
       then "@"
       elsif Path'Length > Root'Length
         and then Path (Path'First .. Path'First + Root'Length) = Root & "/"
       then "@" & Path (Path'First + Root'Length .. Path'Last)
       else Path);

   function Unrooted (Path, Root : String) return String
   is (if Root /= "" and then Path = "@"
       then Root
       elsif Root /= ""
         and then Path'Length > 1
         and then Path (Path'First .. Path'First + 1) = "@/"
       then Root & Path (Path'First + 1 .. Path'Last)
       else Path);

   --  Path is Folder or is below it; every path is below "".
   function Is_Within (Path, Folder : String) return Boolean
   is (Folder = ""
       or else Path = Folder
       or else (Path'Length > Folder'Length
                and then Path (Path'First .. Path'First + Folder'Length)
                         = Folder & "/"));

end Adacache.Shell.Roots;
