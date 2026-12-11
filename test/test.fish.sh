#!/usr/bin/env fish

if test -n "$TRAVIS_BUILD_DIR"
  set CODE_PATH $TRAVIS_BUILD_DIR

  # clean the path on travis
  for val in $PATH
    if test -d $val
      set path $path $val
    end
  end
  set -x PATH $path
else if test -z "$CODE_PATH"
  set CODE_PATH (cd (dirname (status -f))/..; and pwd -P)
end

rm -rf "$CODE_PATH/configurations" "$CODE_PATH/current"

function awsvm_init
  eval $CODE_PATH/bin/awsvm init - fish
end

eval (awsvm_init)

bats $CODE_PATH/test
