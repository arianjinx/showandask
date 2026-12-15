import ShowAndAskCore
import Testing

struct Undo {
  @Test func keepsFiftySteps() {
    var stack = UndoStack(0)
    for value in 1...60 { stack.push(value) }
    var undone = 0
    while stack.canUndo {
      stack.undo()
      undone += 1
    }
    #expect(undone == 50)
    #expect(stack.current == 10)
  }

  @Test func redoFollowsUndo() {
    var stack = UndoStack("a")
    stack.push("b")
    stack.push("c")
    stack.undo()
    stack.undo()
    #expect(stack.current == "a")
    #expect(stack.canUndo == false)
    stack.redo()
    #expect(stack.current == "b")
    stack.redo()
    #expect(stack.current == "c")
    #expect(stack.canRedo == false)
    stack.redo()
    #expect(stack.current == "c")
  }

  @Test func aNewEditClearsRedo() {
    var stack = UndoStack(1)
    stack.push(2)
    stack.push(3)
    stack.undo()
    #expect(stack.canRedo)
    stack.push(4)
    #expect(stack.canRedo == false)
    stack.redo()
    #expect(stack.current == 4)
    stack.undo()
    #expect(stack.current == 2)
  }
}
