--  What stats and why print.

with Adacache.Shell.Stores;

package Adacache.Shell.Reports is

   --  Every name's runs together, or one's when Name is not "".
   function Stats (S : Stores.Store; Name : String) return String;

   --  How the inputs of the name's last run differ from the one before.
   function Why (S : Stores.Store; Name : String) return String;

end Adacache.Shell.Reports;
