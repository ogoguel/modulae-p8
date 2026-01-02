
from pathlib import Path
import os
import sys
from shutil import copyfile

BLOCK_LENGTH = 512

originalDiskImage = "MODULAE-REF.PO"
targetDiskImage = "out/MODULAE-P8.PO"
targetVolume = "MODULAE"

modFile = "MPATCH.SYS#FF2000"
modSourceFile = "MPATCH.S#040000"
modSource = "mpatch"

os.system("mkdir -p out")

def runCadius(_command,_param):
    print(_command)
    cmd = "bin/cadius {} {} {}".format(_command,targetDiskImage,_param)
    print(cmd)
    os.system(cmd)

print("Copy {} to {}".format(originalDiskImage,targetDiskImage))
copyfile(originalDiskImage, targetDiskImage)
runCadius("CATALOG",f"{targetDiskImage}")

print("Compile launcher {}".format(modSource))
cmd = "bin/Merlin32 -v . {}.s".format(modSource)
ret = os.system(cmd )
print(ret)
#if not ret == 1:
#    sys.exit(1)
print("Copy {} to {}".format(modSource,modFile))
copyfile(modSource, modFile)
copyfile(f'{modSource}.s', modSourceFile)

runCadius("ADDFILE","/{} {}".format(targetVolume,modFile))
runCadius("ADDFILE","/{} {}".format(targetVolume,modSourceFile))


runCadius("CATALOG","")