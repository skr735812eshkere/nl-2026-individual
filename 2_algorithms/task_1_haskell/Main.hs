import Data.List (sort)
import System.Directory
import System.Environment (getArgs)
import System.FilePath ((</>))
import Control.Monad (unless)

data Kind = Directory | Regular | Link | Other deriving (Eq)

kind :: FilePath -> IO Kind
kind path = do
  link <- pathIsSymbolicLink path
  if link then return Link else do
    dir <- doesDirectoryExist path
    if dir then return Directory else do
      file <- doesFileExist path
      return (if file then Regular else Other)

compareTrees :: FilePath -> FilePath -> FilePath -> IO (Maybe FilePath)
compareTrees left right relative = do
  namesA <- sort <$> listDirectory (left </> relative)
  namesB <- sort <$> listDirectory (right </> relative)
  walk namesA namesB
  where
    walk [] [] = return Nothing
    walk (a:_) [] = return (Just (relative </> a))
    walk [] (b:_) = return (Just (relative </> b))
    walk (a:restA) (b:restB)
      | a < b = return (Just (relative </> a))
      | b < a = return (Just (relative </> b))
      | otherwise = do
          let path = relative </> a
          ka <- kind (left </> path)
          kb <- kind (right </> path)
          if ka /= kb then return (Just path) else do
            difference <- if ka == Directory then compareTrees left right path else return Nothing
            case difference of
              Just p -> return (Just p)
              Nothing -> walk restA restB

main :: IO ()
main = do
  args <- getArgs
  case args of
    [left, right] -> do
      a <- doesDirectoryExist left
      b <- doesDirectoryExist right
      unless (a && b) (ioError (userError "Both paths must be directories"))
      difference <- compareTrees left right ""
      case difference of
        Nothing -> putStrLn "Structures are equal"
        Just path -> putStrLn ("First difference: " ++ path)
    _ -> ioError (userError "Usage: runghc Main.hs directory1 directory2")
