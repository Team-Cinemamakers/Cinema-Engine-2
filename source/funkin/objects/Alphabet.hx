package funkin.objects;

import flixel.group.FlxSpriteGroup;

class Alphabet extends FlxSpriteGroup{
    var letterScaleValue:Float = 1;
    var desiredHeight:Float = 30;
    public function new(x:Float, y:Float, text:String = "test", desiredHeight:Float = 30){
        super(x, y);
        this.desiredHeight = desiredHeight;
        for(i in 0...text.length){
            var letter:FlxSprite = new FlxSprite();
            var char:String = text.charAt(i);
            if(char == ' '){
                char = 'o';
                letter.visible = false;
            }
            letter.frames = Paths.sparrow("alphabet", 'images/shared', ENGINE, letter, true, true);
            letter.animation.addByPrefix(char, char.toUpperCase() + " bold", 24, true);
            letter.animation.play(char);
            if(i == 0) letterScaleValue = desiredHeight/letter.height;
            letter.scale.set(letterScaleValue, letterScaleValue);
            letter.updateHitbox();
            letter.x = this.x;
            if(i != 0) letter.x = this.members[i-1].x + this.members[i-1].width;
            letter.updateHitbox();
            letter.y = this.y;
            this.add(letter);
        }
    }

    public function changeText(newText:String):Void{
        this.forEach(function(letter:FlxSprite){
            letter.destroy();
        });
        if(newText.length > 0){
            for(i in 0...newText.length){
                var char:String = newText.charAt(i);
                var letter:FlxSprite = new FlxSprite();
                if(char == ' '){
                    char = 'o';
                    letter.visible = false;
                } else {
                    letter.visible = true;
                }
                letter.frames = Paths.sparrow("alphabet", 'images/shared', ENGINE, letter, true, true);
                letter.animation.addByPrefix(char, char.toUpperCase() + " bold", 24, true);
                letter.animation.play(char);
                if(i == 0) letterScaleValue = desiredHeight/letter.height;
                letter.scale.set(letterScaleValue, letterScaleValue);
                letter.updateHitbox();
                letter.x = this.x;
                if(i != 0) letter.x = this.members[i-1].x + this.members[i-1].width;
                letter.updateHitbox();
                letter.y = this.y;
                this.add(letter);
            }
        }
    }
}